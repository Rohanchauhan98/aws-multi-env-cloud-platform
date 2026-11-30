import io, json, sys, time, urllib.request, urllib.error
from PIL import Image

base = sys.argv[1].rstrip("/")

def call(method, path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(base + path, data=data, method=method,
                                 headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            return r.status, json.loads(r.read())
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()

print("health:", call("GET", "/health"))

img = Image.new("RGB", (400, 300))
img.putdata([(x * 255 // 400, y * 255 // 300, 128) for y in range(300) for x in range(400)])
buf = io.BytesIO()
img.save(buf, "PNG")
png = buf.getvalue()
print("png bytes:", len(png))

st, job = call("POST", "/jobs", {"filename": "test.png", "content_type": "image/png"})
print("create job:", st)
if st != 201:
    print(job)
    sys.exit(1)
job_id = job["job_id"]
up = job["upload"]

b = "----e2eboundary"
parts = []
for k, v in up["fields"].items():
    parts.append(f'--{b}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n'.encode())
parts.append(f'--{b}\r\nContent-Disposition: form-data; name="file"; filename="test.png"\r\nContent-Type: image/png\r\n\r\n'.encode())
parts.append(png)
parts.append(f'\r\n--{b}--\r\n'.encode())
req = urllib.request.Request(up["url"], data=b"".join(parts), method="POST",
                             headers={"Content-Type": f"multipart/form-data; boundary={b}"})
try:
    with urllib.request.urlopen(req, timeout=30) as r:
        print("upload HTTP:", r.status)
except urllib.error.HTTPError as e:
    print("upload HTTP:", e.code, e.read().decode()[:300])
    sys.exit(1)

for i in range(30):
    time.sleep(3)
    st, item = call("GET", "/jobs/" + job_id)
    state = item.get("status") if isinstance(item, dict) else item
    print(f"poll {i + 1}: {st} {state}")
    if state in ("DONE", "FAILED"):
        print(json.dumps(item, indent=2))
        break
else:
    print("timed out waiting for DONE/FAILED")