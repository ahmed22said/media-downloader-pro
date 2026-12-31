from sqlalchemy import create_engine
from sqlalchemy.orm import declarative_base, sessionmaker

Base = declarative_base()


def make_engine(database_url: str):
    connect_args = {"check_same_thread": False} if database_url.startswith("sqlite") else {}
    return create_engine(database_url, connect_args=connect_args, pool_pre_ping=True)


class Database:
    """Holds engine + session factory so tests can use an isolated DB."""

    def __init__(self, database_url: str):
        self.engine = make_engine(database_url)
        self.session_factory = sessionmaker(bind=self.engine, autoflush=False, autocommit=False)

    def create_all(self):
        from . import models  # noqa: F401  (register models)

        Base.metadata.create_all(bind=self.engine)

    def session(self):
        return self.session_factory()
