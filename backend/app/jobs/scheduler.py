"""매일 06:30 KST 수집 스케줄 (SPEC 5.2). 기동 시 격자 검증."""
from apscheduler.schedulers.asyncio import AsyncIOScheduler
from apscheduler.triggers.cron import CronTrigger

from app.jobs.collect import collect_general, load_grid, validate_grid


def build_scheduler(source, sessions) -> AsyncIOScheduler:
    grid = load_grid()
    validate_grid(grid)  # 한도 초과면 여기서 기동 실패
    sched = AsyncIOScheduler(timezone="Asia/Seoul")
    sched.add_job(collect_general, CronTrigger(hour=6, minute=30, timezone="Asia/Seoul"),
                  args=[source, sessions, grid], id="collect_general")
    return sched
