import os, uuid, datetime, base64
from typing import Optional, List
from fastapi import FastAPI, UploadFile, File, Form, Depends, HTTPException, Header, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from pydantic import BaseModel
from sqlalchemy import create_engine, Column, Integer, String, DateTime, ForeignKey
from sqlalchemy.orm import sessionmaker, declarative_base, relationship, Session
from passlib.context import CryptContext
import jwt, boto3

JWT_SECRET = os.environ.get("JWT_SECRET", "dev-change-me")
JWT_ALG = "HS256"
DB_URL = "sqlite:///./app.db"
AWS_BUCKET = os.environ.get("AWS_BUCKET", "")
AWS_REGION = os.environ.get("AWS_REGION", "us-east-1")

import boto3, os

def s3():
    sess = boto3.session.Session()
    creds = sess.get_credentials().get_frozen_credentials()
    print("DEBUG: Using AWS region =", os.getenv("AWS_REGION"), "AccessKey =", creds.access_key)
    return sess.client("s3", region_name=os.getenv("AWS_REGION", "us-east-1"))

engine = create_engine(DB_URL, connect_args={"check_same_thread": False})
SessionLocal = sessionmaker(bind=engine, autoflush=False, autocommit=False)
Base = declarative_base()

class User(Base):
    __tablename__ = "users"
    id = Column(Integer, primary_key=True)
    email = Column(String, unique=True, index=True)
    pw_hash = Column(String)
    created_at = Column(DateTime, default=datetime.datetime.utcnow)
    files = relationship("StoredFile", back_populates="owner")

class StoredFile(Base):
    __tablename__ = "files"
    id = Column(Integer, primary_key=True)
    owner_id = Column(Integer, ForeignKey("users.id"))
    filename = Column(String)
    iv_b64 = Column(String)
    s3_key = Column(String)
    size = Column(Integer, default=0)
    created_at = Column(DateTime, default=datetime.datetime.utcnow)
    owner = relationship("User", back_populates="files")

Base.metadata.create_all(bind=engine)

pwd_ctx = CryptContext(schemes=["pbkdf2_sha256"], deprecated="auto")
def hash_pw(pw: str) -> str: return pwd_ctx.hash(pw)
def verify_pw(pw: str, h: str) -> bool: return pwd_ctx.verify(pw, h)

def create_token(user_id: int, email: str) -> str:
    now = datetime.datetime.utcnow()
    payload = {"sub": user_id, "email": email, "iat": int(now.timestamp()), "exp": int((now + datetime.timedelta(days=7)).timestamp())}
    return jwt.encode(payload, JWT_SECRET, algorithm=JWT_ALG)

def s3():
    if not AWS_BUCKET: raise HTTPException(status_code=500, detail="AWS_BUCKET not set")
    return boto3.client("s3", region_name=AWS_REGION)

app = FastAPI(title="ZKShare Sem5")

# CORS: explicitly allow your web origins + Authorization header
app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "http://localhost:54554",
        "http://127.0.0.1:54554",
        "http://localhost:5173",
        "http://127.0.0.1:5173",
        "http://localhost:3000",
        "http://127.0.0.1:3000",
        "*",
    ],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*", "Authorization", "authorization", "Content-Type"],
)

def get_db():
    db = SessionLocal()
    try: yield db
    finally: db.close()

class AuthIn(BaseModel):
    email: str
    password: str
class AuthOut(BaseModel):
    token: str
    email: str
class FileItem(BaseModel):
    id: int
    filename: str
    size: int
    created_at: datetime.datetime

def _extract_bearer(h: Optional[str]) -> Optional[str]:
    if not h: return None
    v = h.strip().strip('"').strip("'")
    if v.lower().startswith("bearer "): v = v[7:]
    return v.strip()

def _current_user(Authorization: Optional[str], db: Session) -> User:
    token = _extract_bearer(Authorization)
    if not token: raise HTTPException(status_code=401, detail="Missing token")
    try:
        data = jwt.decode(token, JWT_SECRET, algorithms=[JWT_ALG])
    except Exception:
        raise HTTPException(status_code=401, detail="Invalid token")
    u = db.query(User).filter(User.id == data.get("sub")).first()
    if not u: raise HTTPException(status_code=401, detail="User not found")
    return u

@app.post("/auth/register", response_model=AuthOut)
def register(data: AuthIn, db: Session = Depends(get_db)):
    if db.query(User).filter(User.email == data.email).first():
        raise HTTPException(status_code=400, detail="Email already registered")
    u = User(email=data.email, pw_hash=hash_pw(data.password))
    db.add(u); db.commit(); db.refresh(u)
    return {"token": create_token(u.id, u.email), "email": u.email}

@app.post("/auth/login", response_model=AuthOut)
def login(data: AuthIn, db: Session = Depends(get_db)):
    u = db.query(User).filter(User.email == data.email).first()
    if not u or not verify_pw(data.password, u.pw_hash):
        raise HTTPException(status_code=401, detail="Bad credentials")
    return {"token": create_token(u.id, u.email), "email": u.email}

@app.get("/auth/me")
def me(Authorization: Optional[str] = Header(default=None), db: Session = Depends(get_db)):
    u = _current_user(Authorization, db)
    return {"id": u.id, "email": u.email}

@app.get("/files", response_model=List[FileItem])
def list_files(Authorization: Optional[str] = Header(default=None), db: Session = Depends(get_db)):
    me = _current_user(Authorization, db)
    rows = db.query(StoredFile).filter(StoredFile.owner_id == me.id).order_by(StoredFile.id.desc()).all()
    return [FileItem(id=r.id, filename=r.filename, size=r.size, created_at=r.created_at) for r in rows]

@app.post("/files/upload")
async def upload_file(Authorization: Optional[str] = Header(default=None), file: UploadFile = File(...), filename: str = Form(...), iv_b64: str = Form(...), db: Session = Depends(get_db)):
    me = _current_user(Authorization, db)
    content = await file.read()
    file_uuid = str(uuid.uuid4())
    key = f"users/{me.id}/{file_uuid}.bin"
    s3().put_object(Bucket=AWS_BUCKET, Key=key, Body=content)
    row = StoredFile(owner_id=me.id, filename=filename, iv_b64=iv_b64, s3_key=key, size=len(content))
    db.add(row); db.commit(); db.refresh(row)
    return {"file_id": row.id}

@app.get("/files/{file_id}/download")
def download_file(file_id: int, Authorization: Optional[str] = Header(default=None), db: Session = Depends(get_db)):
    me = _current_user(Authorization, db)
    r = db.query(StoredFile).filter(StoredFile.id == file_id, StoredFile.owner_id == me.id).first()
    if not r: raise HTTPException(status_code=404, detail="File not found")
    obj = s3().get_object(Bucket=AWS_BUCKET, Key=r.s3_key)
    blob = obj["Body"].read()
    return JSONResponse({"filename": r.filename, "iv_b64": r.iv_b64, "data_b64": base64.b64encode(blob).decode("utf-8")})

# DEBUG: shows what headers your browser actually sent (to prove if Authorization arrives)
@app.get("/debug/headers")
def debug_headers(req: Request):
    return {"headers": dict(req.headers)}

@app.get("/health")
def health(): return {"ok": True}