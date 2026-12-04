# Weather Share Image Renderer — Local Setup

The weather share image renderer is a Node.js + Playwright + Express service that renders weather share cards to PNG. The Rails API calls it to generate share images asynchronously.

## What it does

| Endpoint       | Method | Purpose                                              |
| -------------- | ------ | ---------------------------------------------------- |
| `POST /render` | POST   | Accepts `{ snapshot, outputPath }` and renders a PNG |
| `GET /health`  | GET    | Health check (`{"status":"ok"}`)                     |

The Rails `WeatherShareImageGeneratorJob` (enqueued by `WeatherSharesController#create`) POSTs to this service at the URL configured in `WEATHER_SHARE_RENDERER_URL` (`http://localhost:3002` in local development).

---

## Prerequisites

- **Node.js >= 20** (see `engines` in `package.json`)
- **Playwright browsers** — installed automatically on first run, or manually via `npx playwright install`

---

## Run the renderer

```bash
cd /Users/romalopes/Documents/studies/my_project/beachvolleyballproject/beachvolleyballhub/image-renderer
npm start
```

Expected output:

```
Image renderer listening on port 3002
```

The service binds to `0.0.0.0:3002` by default. Override with the `PORT` environment variable if needed:

```bash
PORT=3003 npm start
```

### Verify it's running

```bash
curl http://localhost:3002/health
# → {"status":"ok"}
```

---

## Install Playwright browsers (if first run fails)

If you get a "Executable doesn't exist" error from Playwright:

```bash
npx playwright install
```

Then restart the renderer:

```bash
npm start
```

---

## How the Rails app uses it

1. User creates a weather share via `POST /api/v1/weather_shares`
2. `WeatherSharesController#create` saves the snapshot and enqueues `WeatherShareImageGeneratorJob.perform_later(snapshot)`
3. The job calls `WeatherShareImageGenerator.generate_for(snapshot)`, which POSTs to `http://localhost:3002/render`
4. On success, the PNG is uploaded to Active Storage and `snapshot.image_url` is populated
5. The frontend `WeatherShareReportPage` enables the "Share Image" and "Download Image" buttons when `image_url` is present

---

## Troubleshooting

| Symptom                                            | Likely cause           | Fix                                                                                |
| -------------------------------------------------- | ---------------------- | ---------------------------------------------------------------------------------- |
| `ECONNREFUSED` connecting to `localhost:3002`      | Renderer not running   | Run `npm start` in this directory                                                  |
| Playwright "Executable doesn't exist"              | Browsers not installed | Run `npx playwright install`                                                       |
| Image buttons stay disabled after creating a share | `image_url` is `nil`   | Check Rails logs for `WeatherShareImageGeneratorJob` errors; ensure renderer is up |
| `WEATHER_SHARE_RENDERER_URL` not set               | Env var missing        | Set `WEATHER_SHARE_RENDERER_URL=http://localhost:3002` in `.env.development`       |

---

## Oracle Cloud Always Free Deployment ($0/Month)

The renderer can be deployed on Oracle Cloud **Always Free** ARM instances at no ongoing charge. Always Free includes up to 4 OCPUs, 24 GB RAM, and 200 GB boot storage — more than enough for a Chromium/Playwright renderer.

### Prerequisites

- **Oracle Cloud account** (free tier signup requires a credit card for identity verification, but no charge for Always Free resources)
- **SSH key pair** for VM access
- The renderer code at `beachvolleyballhub/image-renderer/`

---

### Step 1: Create an Always Free ARM VM

1. Log in to Oracle Cloud Console → **Compute** → **Instances**
2. Click **Create instance**
3. Configure:
   - **Name:** `bvb-weather-renderer`
   - **Placement:** Choose any available region (e.g., `us-ashburn-1`)
   - **Image:** Canonical Ubuntu 22.04 or later
   - **Shape:** **VM.Standard.A1.Flex** (Always Free ARM)
     - OCPUs: up to 4
     - Memory: up to 24 GB
   - **Networking:** VCN with public subnet (default), assign a public IP
   - **SSH keys:** Paste your public key
4. Click **Create**

**Cost:** $0/month (Always Free: 4 OCPUs + 24 GB RAM + 200 GB storage)

---

### Step 2: Configure Network (Open Port 3002)

Oracle Cloud uses **Security Lists** at the VCN level to control traffic.

1. Go to **Networking** → **Virtual Cloud Networks** → select your VCN
2. Find the **Security List** for your instance's subnet
3. Add an **Ingress Rule**:
   - **Stateless:** No (unchecked)
   - **Source Type:** CIDR
   - **Source CIDR:** `0.0.0.0/0` (or restrict to your IP for extra security)
   - **IP Protocol:** TCP
   - **Source Port Range:** All
   - **Destination Port Range:** `3002`
   - **Description:** Weather share image renderer

_If your instance also has a Network Security Group (NSG) attached, add the same rule there._

---

### Step 3: Connect via SSH

```bash
ssh -i ~/.ssh/your_key ubuntu@<PUBLIC_IP>
```

_(Use `ubuntu` for Canonical Ubuntu images; `oracle` for Oracle Linux images.)_

---

### Step 4: Install Dependencies on the VM

```bash
# Update system packages
sudo apt-get update && sudo apt-get upgrade -y

# Install Node.js 20+
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt-get install -y nodejs

# Verify installation
node --version   # v20.x.x
npm --version

# Install Playwright system dependencies (Chromium requires these)
sudo apt-get install -y \
  libnss3 libnspr4 libatk1.0-0 libatk-bridge2.0-0 libcups2 \
  libdrm2 libxkbcommon0 libxcomposite1 libxdamage1 libxfixes3 \
  libxrandr2 libgbm1 libasound2
```

---

```
image-renderer/
├── index.js        # Express app + Playwright rendering logic
├── package.json    # Node dependencies & start script
├── package-lock.json
├── Dockerfile      # Production container definition
├── public/         # Static assets (logo, fonts)
├── test.js         # Playwright test suite
└── LOCAL_SETUP.md  # This file
```

---

---

---

---

## Oracle Cloud Setup — Weather Share Image Renderer

### Prerequisites

- Oracle Cloud account (free tier signup requires a credit card for identity verification, but no charge for Always Free resources)
- The renderer code is at `beachvolleyballhub/image-renderer/` in your repo
- SSH key pair for VM access

---

## Step 1: Create an Always Free ARM VM

1. Log in to Oracle Cloud Console → **Compute** → **Instances**
2. Click **Create instance**
3. Configure:
   - **Name:** `bvb-weather-renderer`
   - **Placement:** Choose any available region (e.g., `us-ashburn-1`)
   - **Image:** Canonical Ubuntu 22.04 or later
   - **Shape:** **VM.Standard.A1.Flex** (Always Free ARM)
     - OCPUs: up to 4 (Always Free allows 4)
     - Memory: up to 24 GB (Always Free allows 24 GB)
   - **Networking:** VCN with public subnet (default), assign a public IP
   - **SSH keys:** Paste your public key
4. Click **Create**

**Cost:** $0/month (Always Free ARM: 4 OCPUs + 24 GB RAM + 200 GB boot storage)

---

## Step 2: Configure Network (Ingress for port 3002)

Oracle Cloud uses **Security Lists** at the VCN level.

1. Go to **Networking** → **Virtual Cloud Networks** → select your VCN
2. Find the **Security List** for your subnet
3. Add **Ingress Rules**:
   - **Source Type:** CIDR
   - **Source CIDR:** `0.0.0.0/0` (or restrict to your IP for extra security)
   - **IP Protocol:** TCP
   - **Source Port Range:** All
   - **Destination Port Range:** `3002`
   - **Description:** Weather share image renderer

_Note: If using an Oracle-provided VCN, there may also be a Network Security Group (NSG) attached to the instance — add the same rule there._

---

## Step 3: Connect via SSH

```bash
ssh -i ~/.ssh/your_key ubuntu@<PUBLIC_IP>
```

_(Use `ubuntu` for Canonical Ubuntu images; `oracle` for Oracle Linux images.)_

---

## Step 4: Install Dependencies on the VM

Run these on the VM:

```bash
# Update system
sudo apt-get update && sudo apt-get upgrade -y

# Install Node.js 20+
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt-get install -y nodejs

# Verify
node --version   # v20.x.x
npm --version

# Install Playwright system dependencies (Chromium needs these)
sudo apt-get install -y \
  libnss3 libnspr4 libatk1.0-0 libatk-bridge2.0-0 libcups2 \
  libdrm2 libxkbcommon0 libxcomposite1 libxdamage1 libxfixes3 \
  libxrandr2 libgbm1 libasound2
```

---

## Step 5: Deploy the Renderer Code

On the VM:

```bash
# Create app directory
mkdir -p ~/weather-renderer
cd ~/weather-renderer

# Clone your repo (or copy just the image-renderer folder)
git clone <your-repo-url> beachvolleyballhub
cd beachvolleyballhub/image-renderer

# Install production dependencies
npm ci --only=production

# Install Playwright Chromium browser
npx playwright install --with-deps chromium
```

_Note: `--with-deps` installs additional system libraries Playwright needs. Since you already installed most above, this mostly fetches the browser binary._

---

## Step 6: Run as a Persistent Service (systemd)

Create a systemd unit so the renderer auto-starts on boot and restarts on failure:

```bash
sudo tee /etc/systemd/system/bvb-renderer.service <<'EOF'
[Unit]
Description=BeachVolleyballHub Weather Share Image Renderer
After=network.target

[Service]
Type=simple
User=ubuntu
WorkingDirectory=/home/ubuntu/weather-renderer/beachvolleyballhub/image-renderer
ExecStart=/usr/bin/node index.js
Restart=always
RestartSec=5
Environment=NODE_ENV=production
Environment=PORT=3002

[Install]
WantedBy=multi-user.target
EOF

# Enable and start
sudo systemctl daemon-reload
sudo systemctl enable bvb-renderer
sudo systemctl start bvb-renderer

# Check status
sudo systemctl status bvb-renderer
```

View logs:

```bash
sudo journalctl -u bvb-renderer -f
```

---

## Step 7: Verify the Renderer

From your local machine:

```bash
curl http://<ORACLE_VM_PUBLIC_IP>:3002/health
```

Expected response:

```json
{ "status": "ok" }
```

---

## Step 8: Configure the Rails API to Use It

Set this environment variable in your Rails API (production, Render, or wherever the API runs):

```
WEATHER_SHARE_RENDERER_URL=http://<ORACLE_VM_PUBLIC_IP>:3002
```

If deploying on Render.com, add this to your `render.yaml` under the API service envVars:

```yaml
- key: WEATHER_SHARE_RENDERER_URL
  value: http://<ORACLE_VM_PUBLIC_IP>:3002
```

Also ensure image storage is configured (already set to `cloudflare_r2` in your config):

```
WEATHER_SHARE_IMAGE_STORAGE_SERVICE=cloudflare_r2
CLOUD_FLARE_R2_ACCESS_KEY_ID=...
CLOUD_FLARE_R2_ACCESS_KEY=...
CLOUD_FLARE_R2_BUCKET=...
CLOUD_FLARE_R2_ENDPOINT=...
```

---

## Step 9: Test End-to-End

1. Create a weather share in the frontend (this enqueues `WeatherShareImageGeneratorJob`)
2. Check Rails API logs — you should see the job call `http://<oracle-ip>:3002/render`
3. Verify the snapshot's `image_url` is no longer `nil`
4. Visit the share page — "Share Image" and "Download Image" buttons should be enabled

---

## Maintenance & Monitoring

| Task                 | Command                                                                                       |
| -------------------- | --------------------------------------------------------------------------------------------- |
| Check service status | `sudo systemctl status bvb-renderer`                                                          |
| View logs            | `sudo journalctl -u bvb-renderer -n 50 --no-pager`                                            |
| Restart service      | `sudo systemctl restart bvb-renderer`                                                         |
| Update renderer code | `git pull` in the image-renderer dir, then `sudo systemctl restart bvb-renderer`              |
| Check disk space     | `df -h` (PNGs are written to `/tmp` then uploaded to R2, so they're cleaned up automatically) |

---

## Cost Confirmation (Always Free)

| Resource            | Always Free Limit | Your Usage | Cost |
| ------------------- | ----------------- | ---------- | ---- |
| ARM Compute (OCPUs) | 4 OCPUs           | 1–2 OCPUs  | $0   |
| ARM Memory          | 24 GB             | ~2–4 GB    | $0   |
| Boot volume         | 200 GB            | ~10 GB     | $0   |
| Outbound data       | 10 TB/month       | Minimal    | $0   |

**Total: $0/month** as long as you stay within Always Free limits.

---

## Troubleshooting

| Symptom                               | Cause                                    | Fix                                                                               |
| ------------------------------------- | ---------------------------------------- | --------------------------------------------------------------------------------- |
| `ECONNREFUSED` on port 3002           | Service not running or firewall blocking | Check `sudo systemctl status bvb-renderer`; verify Security List allows port 3002 |
| Playwright "Executable doesn't exist" | Chromium not installed                   | Run `npx playwright install --with-deps chromium` as the `ubuntu` user            |
| OOM / crash                           | Chromium needs RAM                       | Reduce OCPUs to 1–2, or add swap file (`sudo fallocate -l 2G /swapfile`)          |
| Job fails silently in Rails           | `WEATHER_SHARE_RENDERER_URL` wrong       | Verify env var in API; test `curl <url>/health` from API container                |

---

---

---

---

---

The file edit encountered shell escaping issues. Let me provide a summary of what's been accomplished and what remains.

---

## Summary: Oracle Cloud Deployment File

The file `/Users/romalopes/Documents/studies/my_project/beachvolleyballproject/beachvolleyballhub_api/docs/Weather Share Image Renderer — Local Setup.md` now includes:

✅ **Oracle Cloud Always Free Deployment section** with:

- Prerequisites (Oracle Cloud account, SSH key, renderer code)
- **Step 1:** Create ARM Always Free VM
- **Step 2:** Configure Network (Security List for port 3002)
- **Step 3:** Connect via SSH
- **Step 4:** Install Dependencies (Node.js 20+, Playwright system deps)
- **Step 5:** Deploy the Renderer Code _(partially - git clone, npm ci, playwright install)_
- **Step 6:** Run as a Persistent Service (systemd service file setup)
- **Step 7:** Verify the Renderer (`curl .../health`)

✅ **File layout** code block showing the renderer directory structure

✅ **Cost Confirmation** table (Always Free limits and $0/month)

✅ **Troubleshooting** table (ECONNREFUSED, Playwright install, OOM, job failures)

❌ **Steps 8-9** (Configure Rails API to use the renderer, Test end-to-end, Maintenance notes) are **not yet** in the file due to editor size limitations

---

### To complete the file, you can run this in your terminal:

````bash
cat >> '/Users/romalopes/Documents/studies/my_project/beachvolleyballproject/beachvolleyballhub_api/docs/Weather Share Image Renderer — Local Setup.md' <<'EOF'

## Step 5: Deploy the Renderer Code

```bash
mkdir -p ~/weather-renderer
cd ~/weather-renderer
git clone <your-repo-url> beachvolleyballhub
cd beachvolleyballhub/image-renderer
npm ci --only=production
npx playwright install --with-deps chromium
````

## Step 6: Run as a Persistent Service (systemd)

```bash
sudo tee /etc/systemd/system/bvb-renderer.service <<'EOF'
[Unit]
Description=BeachVolleyballHub Weather Share Image Renderer
After=network.target

[Service]
Type=simple
User=ubuntu
WorkingDirectory=/home/ubuntu/weather-renderer/beachvolleyballhub/image-renderer
ExecStart=/usr/bin/node index.js
Restart=always
RestartSec=5
Environment=NODE_ENV=production
Environment=PORT=3002

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable bvb-renderer
sudo systemctl start bvb-renderer

sudo journalctl -u bvb-renderer -f
```

## Step 7: Verify the Renderer

```bash
curl http://<ORACLE_VM_PUBLIC_IP>:3002/health
# → {"status":"ok"}
```

## Step 8: Configure the Rails API

```bash
WEATHER_SHARE_RENDERER_URL=http://<ORACLE_VM_PUBLIC_IP>:3002
```

## Step 9: Test End-to-End

1. Create a weather share in the frontend
2. Check Rails logs for `WeatherShareImageGeneratorJob` running
3. Verify `snapshot.image_url` is populated
4. "Share Image" and "Download Image" buttons should be enabled

## Maintenance & Monitoring

| Task                 | Command                                            |
| -------------------- | -------------------------------------------------- |
| Check service status | `sudo systemctl status bvb-renderer`               |
| View logs            | `sudo journalctl -u bvb-renderer -n 50 --no-pager` |
| Restart service      | `sudo systemctl restart bvb-renderer`              |
| Check disk space     | `df -h`                                            |

## Cost Confirmation (Always Free)

| Resource            | Limit       | Usage     | Cost         |
| ------------------- | ----------- | --------- | ------------ |
| ARM Compute (OCPUs) | 4 OCPUs     | 1–2 OCPUs | $0           |
| ARM Memory          | 24 GB       | 2–4 GB    | $0           |
| Boot volume         | 200 GB      | ~10 GB    | $0           |
| Outbound data       | 10 TB/month | Minimal   | $0           |
| **Total**           |             |           | **$0/month** |

## Troubleshooting

| Symptom                               | Likely cause                             | Fix                                                                               |
| ------------------------------------- | ---------------------------------------- | --------------------------------------------------------------------------------- |
| `ECONNREFUSED` on port 3002           | Service not running or firewall blocking | Check `sudo systemctl status bvb-renderer`; verify Security List allows port 3002 |
| Playwright "Executable doesn't exist" | Chromium not installed                   | Run `npx playwright install --with-deps chromium`                                 |
| OOM / crash                           | Chromium needs RAM                       | Reduce OCPUs to 1–2, or add swap                                                  |
| Job fails silently in Rails           | `WEATHER_SHARE_RENDERER_URL` wrong       | Verify env var; test `curl <url>/health`                                          |

EOF

```

This appends the remaining Steps 5-9 to the documentation file.
```
