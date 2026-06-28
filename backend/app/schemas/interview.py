"""
AI 面试接口 Pydantic Schema
"""

from datetime import datetime
from typing import Any

from pydantic import BaseModel, Field


class InterviewSessionCreateRequest(BaseModel):
    """创建面试会话请求"""

    title: str | None = Field(default=None, max_length=256, description="面试标题")
    target_position: str = Field(..., min_length=1, max_length=128, description="目标岗位")
    interview_type: str = Field(default="technical", max_length=64, description="面试类型")
    difficulty: str = Field(default="medium", max_length=32, description="难度")
    question_count: int = Field(default=5, ge=1, le=20, description="题目数量")
    answer_mode: str = Field(default="text", max_length=32, description="回答方式")
    conversation_id: int | None = Field(default=None, ge=1, description="关联对话ID")
    use_profile: bool = Field(default=False, description="是否使用个人资料生成配置")


class InterviewAnswerRequest(BaseModel):
    """提交面试回答请求"""

    answer_text: str | None = Field(default=None, description="文字回答")
    answer_audio_url: str | None = Field(default=None, max_length=512, description="音频回答地址")
    answer_duration_seconds: int | None = Field(default=None, ge=0, description="回答时长")
    recording_id: int | None = Field(default=None, ge=1, description="录音记录ID")


class InterviewTurnResponse(BaseModel):
    """面试问答轮次响应"""

    id: int
    session_id: int
    question_index: int
    question: str
    answer_text: str | None = None
    answer_audio_url: str | None = None
    answer_duration_seconds: int | None = None
    score: float | None = None
    feedback: str | None = None
    suggestion: str | None = None
    created_at: datetime
    answered_at: datetime | None = None

    model_config = {"from_attributes": True}


class InterviewSessionResponse(BaseModel):
    """面试会话响应"""

    id: int
    user_id: int
    conversation_id: int | None = None
    title: str
    target_position: str
    interview_type: str
    difficulty: str
    question_count: int
    answer_mode: str
    status: str
    total_score: float | None = None
    report: dict[str, Any] | None = None
    started_at: datetime | None = None
    ended_at: datetime | None = None
    created_at: datetime

    model_config = {"from_attributes": True}


class InterviewSessionDetailResponse(InterviewSessionResponse):
    """面试会话详情响应"""

    turns: list[InterviewTurnResponse] = Field(default_factory=list)


class InterviewReportResponse(BaseModel):
    """面试报告响应"""

    session_id: int
    total_score: float
    status: str
    summary: str
    score_basis: str | None = None
    dimension_scores: dict[str, float] = Field(default_factory=dict)
    turn_performance: list[dict[str, Any]] = Field(default_factory=list)
    strengths: list[str] = Field(default_factory=list)
    weaknesses: list[str] = Field(default_factory=list)
    suggestions: list[str] = Field(default_factory=list)
    action_plan: list[str] = Field(default_factory=list)
    generated_at: datetime

    model_config = {"from_attributes": True}
