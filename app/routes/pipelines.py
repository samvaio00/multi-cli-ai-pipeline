from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.db import get_db
from app.models.pipeline import PipelineDefinition
from app.schemas.pipeline import PipelineCreate, PipelineOut, PipelineUpdate

router = APIRouter(prefix="/pipelines", tags=["pipelines"])


def _to_out(model: PipelineDefinition) -> PipelineOut:
    return PipelineOut(
        id=model.id,
        name=model.name,
        description=model.description,
        project_path=model.project_path,
        enabled_steps=[s for s in model.enabled_steps.split(",") if s],
        created_at=model.created_at,
        updated_at=model.updated_at,
    )


@router.get("", response_model=list[PipelineOut])
def list_pipelines(db: Session = Depends(get_db)):
    rows = db.query(PipelineDefinition).order_by(PipelineDefinition.id.desc()).all()
    return [_to_out(r) for r in rows]


@router.post("", response_model=PipelineOut)
def create_pipeline(payload: PipelineCreate, db: Session = Depends(get_db)):
    item = PipelineDefinition(
        name=payload.name,
        description=payload.description,
        project_path=payload.project_path,
        enabled_steps=",".join(payload.enabled_steps),
    )
    db.add(item)
    db.commit()
    db.refresh(item)
    return _to_out(item)


@router.get("/{pipeline_id}", response_model=PipelineOut)
def get_pipeline(pipeline_id: int, db: Session = Depends(get_db)):
    item = db.get(PipelineDefinition, pipeline_id)
    if not item:
        raise HTTPException(status_code=404, detail="Pipeline not found")
    return _to_out(item)


@router.put("/{pipeline_id}", response_model=PipelineOut)
def update_pipeline(pipeline_id: int, payload: PipelineUpdate, db: Session = Depends(get_db)):
    item = db.get(PipelineDefinition, pipeline_id)
    if not item:
        raise HTTPException(status_code=404, detail="Pipeline not found")
    item.name = payload.name
    item.description = payload.description
    item.project_path = payload.project_path
    item.enabled_steps = ",".join(payload.enabled_steps)
    db.commit()
    db.refresh(item)
    return _to_out(item)
