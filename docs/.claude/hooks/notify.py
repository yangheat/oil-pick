"""Notification 훅: Claude가 입력이나 승인을 기다릴 때 소리로 알린다."""
import sys

try:
    import winsound
    winsound.MessageBeep(winsound.MB_ICONASTERISK)
except Exception:
    sys.stdout.write("\a")
