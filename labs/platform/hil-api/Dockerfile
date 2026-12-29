# Mock HIL controller used by Labs 14, 24, and the capstone.
FROM python:3.13-slim-bookworm@sha256:e7eb637a371cde6969075753238611dfda78dc9eeea4b5790708ebf4f1addee7
RUN useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin hil
COPY server.py /srv/server.py
ENV HIL_BIND=0.0.0.0 HIL_PORT=8088 PYTHONDONTWRITEBYTECODE=1
USER 10001
EXPOSE 8088
HEALTHCHECK --interval=5s --timeout=2s CMD ["python3", "-c", "import urllib.request as u; u.urlopen('http://127.0.0.1:8088/healthz')"]
ENTRYPOINT ["python3", "/srv/server.py"]
