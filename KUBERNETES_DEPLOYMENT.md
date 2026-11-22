# CampusTrack – Kubernetes Deployment Guide (Phase 8)
**Project:** CampusTrack – Student Attendance and Notification Portal  
**Document:** Kubernetes Production Architecture, Local Cluster Setup & Operations  
**Phase:** 8 of SPM / ABL Engineering Lifecycle

---

## 1. System & Kubernetes Architecture

CampusTrack is deployed on a Kubernetes cluster using a resilient, multi-replica microservices architecture. All application pods communicate over the internal cluster DNS network (`.cluster.local`), while persistent volume claims ensure database immutability.

```
                                  [ Client Browser ]
                                          │
                  ┌───────────────────────┴───────────────────────┐
                  │                                               │
          NodePort 30173 (Frontend)                       NodePort 30500 (Backend API)
                  │                                               │
                  ▼                                               ▼
       [ Service: frontend ]                           [ Service: backend ]
         (Type: NodePort)                                (Type: NodePort)
                  │                                               │
      ┌───────────┴───────────┐                       ┌───────────┴───────────┐
      │                       │                       │                       │
      ▼                       ▼                       ▼                       ▼
[ Pod: frontend-1 ]     [ Pod: frontend-2 ]     [ Pod: backend-1 ]      [ Pod: backend-2 ]
 (React + Nginx)         (React + Nginx)         (Node.js Express)       (Node.js Express)
      │                       │                       │                       │
      └───────────┬───────────┘                       └───────────┬───────────┘
                  │                                               │
                  │ Reverse Proxy /api/v1                         │ Port 27017 (TCP)
                  └──────────────────────────────────────────────►│
                                                                  │
                                                                  ▼
                                                         [ Service: mongodb ]
                                                          (Type: ClusterIP)
                                                                  │
                                                                  ▼
                                                         [ Pod: mongodb-1 ]
                                                          (Mongo 7.0 Engine)
                                                                  │
                                                                  ▼
                                                        [ PVC: mongodb-pvc ]
                                                        (Persistent Storage)
```

### Deployed Workloads & Services

| Workload / Service | Kubernetes Kind | Replicas | Internal Port | External NodePort | Purpose |
| :--- | :--- | :---: | :---: | :---: | :--- |
| **`mongodb`** | Deployment + PVC | 1 | `27017` | None (ClusterIP) | Persistent NoSQL database storage mounted to `mongodb-pvc`. |
| **`backend`** | Deployment + Service | 2 | `5000` | `30500` | High-availability Node.js REST API with health probes (`/api/v1/health`). |
| **`frontend`** | Deployment + Service | 2 | `80` | `30173` | Load-balanced React/Vite SPA on Nginx Alpine with SPA routing. |
| **`campustrack-config`** | ConfigMap | — | — | — | Non-sensitive runtime variables (`PORT`, `MONGODB_URI`, `CLIENT_URL`). |
| **`campustrack-secret`** | Secret | — | — | — | Secure cryptographic secrets (`JWT_SECRET`, `JWT_EXPIRES_IN`). |

---

## 2. Kubernetes Local Cluster Prerequisites (Windows 11)

To run this Kubernetes deployment on Windows 11 without incurring cloud expenses, choose either **Option A (Docker Desktop Kubernetes)** or **Option B (Minikube)**.

### Option A: Docker Desktop Kubernetes (Recommended & Easiest)
If you install Docker Desktop:
1. Open Docker Desktop Settings (gear icon).
2. Navigate to the **Kubernetes** tab.
3. Check **"Enable Kubernetes"** and click **"Apply & restart"**.
4. Docker will automatically install and configure `kubectl` and a single-node local Kubernetes cluster.
5. Verify via PowerShell:
   ```powershell
   kubectl version --client
   kubectl cluster-info
   kubectl get nodes
   ```

### Option B: Minikube (Lightweight & Free)
If Docker Desktop is not preferred, Minikube can run using the WSL 2 or Hyper-V driver:
1. **Install `kubectl` and `minikube` via Windows Package Manager (PowerShell as Admin):**
   ```powershell
   winget install -e --id Kubernetes.kubectl
   winget install -e --id Kubernetes.minikube
   ```
2. **Start the Minikube cluster:**
   ```powershell
   minikube start --driver=docker
   # or with WSL2: minikube start --driver=virtualbox / hyperv
   ```
3. **Verify cluster status:**
   ```powershell
   minikube status
   kubectl get nodes
   ```

---

## 3. Building and Loading Local Docker Images

Before applying manifests, build the production Docker images:

```powershell
# 1. Build Frontend Image
docker build -t campustrack-frontend:latest ./client

# 2. Build Backend Image
docker build -t campustrack-backend:latest ./server
```

*(If using Minikube, load the images into the Minikube internal registry):*
```powershell
minikube image load campustrack-frontend:latest
minikube image load campustrack-backend:latest
```

---

## 4. Deploying to Kubernetes

Deploy all components in one step using Kubernetes manifests:

```powershell
# 1. Navigate to project root
cd "C:\Users\Shreya itagi\OneDrive\Desktop\SPM\Student-Attendance-System"

# 2. Apply all manifests in the k8s folder
kubectl apply -f k8s/
```

Expected output:
```text
configmap/campustrack-config created
secret/campustrack-secret created
persistentvolumeclaim/mongodb-pvc created
deployment.apps/mongodb created
service/mongodb created
deployment.apps/backend created
service/backend created
deployment.apps/frontend created
service/frontend created
```

---

## 5. Checking Deployment and Pod Status

### Check Pod Health
```powershell
kubectl get pods -l app.kubernetes.io/name=campustrack -o wide
```
Verify that all 5 pods (`frontend` x 2, `backend` x 2, `mongodb` x 1) show `STATUS: Running` and `READY: 1/1`.

### Check Services and NodePorts
```powershell
kubectl get svc -l app.kubernetes.io/name=campustrack
```

### View Real-Time Pod Logs
* **Backend API Pods:**
  ```powershell
  kubectl logs -l app=backend --tail=100 -f
  ```
* **Frontend Pods:**
  ```powershell
  kubectl logs -l app=frontend --tail=100 -f
  ```
* **MongoDB Pod:**
  ```powershell
  kubectl logs -l app=mongodb --tail=100 -f
  ```

---

## 6. Accessing the Deployed Application

### Method 1: Via Port-Forwarding (Universal & Most Reliable)
Keep this running in a PowerShell tab:
```powershell
# Forward frontend to localhost:5173
kubectl port-forward svc/frontend 5173:80

# (Optional) Forward backend directly to localhost:5000
kubectl port-forward svc/backend 5000:5000
```
Open your browser at:
* **Frontend:** [http://localhost:5173](http://localhost:5173)
* **Backend Health Check:** [http://localhost:5000/api/v1/health](http://localhost:5000/api/v1/health)

### Method 2: Via NodePort (Direct Access)
* **Frontend:** [http://localhost:30173](http://localhost:30173) (or `http://<minikube-ip>:30173`)
* **Backend API:** [http://localhost:30500/api/v1/health](http://localhost:30500/api/v1/health)

*(If using Minikube, open the service directly):*
```powershell
minikube service frontend
```

---

## 7. Testing the Deployed Application

Once accessed, test the full application workflow:
1. **Health Verification:** Open [http://localhost:5000/api/v1/health](http://localhost:5000/api/v1/health) and ensure status is `"healthy"` and database `"connected"`.
2. **Admin Login:** Log in with `admin@attendance.edu` / `Admin@123456`.
3. **Faculty Attendance Marking:** Log in with `ramesh@attendance.edu` / `Faculty@123456`, select course `CS501`, mark attendance for a session.
4. **Student Self-Service Portal:** Log in with `student@attendance.edu` / `Student@123456` or register a new student via [http://localhost:5173/signup](http://localhost:5173/signup).
5. **High Availability Test:** Delete one backend pod and observe Kubernetes immediately recreating a replacement pod with zero downtime:
   ```powershell
   kubectl delete pod -l app=backend --wait=false
   kubectl get pods -w
   ```

---

## 8. Maintenance & Teardown Commands

### Restart Deployments (Rolling Update)
```powershell
kubectl rollout restart deployment backend
kubectl rollout restart deployment frontend
```

### Delete/Teardown Deployments
To delete all application pods and services while preserving the persistent database:
```powershell
kubectl delete -f k8s/backend-deployment.yaml
kubectl delete -f k8s/frontend-deployment.yaml
```

To delete the entire cluster deployment including database:
```powershell
kubectl delete -f k8s/
```

---

## 9. Required Screenshots for College ABL Report

Capture the following 5 screenshots for your final project documentation:

1. **Kubernetes Cluster Info:** Terminal output of `kubectl cluster-info` and `kubectl get nodes`.
2. **Kubernetes Pods Running:** Terminal output of `kubectl get pods -o wide` showing all 5 pods (`frontend` x 2, `backend` x 2, `mongodb` x 1) in `Running` status.
3. **Kubernetes Services & NodePorts:** Terminal output of `kubectl get svc` showing NodePort `30173` and `30500`.
4. **Browser — Health Probe:** Browser displaying `{"status": "healthy", "database": {"status": "connected"}}` at `http://localhost:5000/api/v1/health` or `http://localhost:30500/api/v1/health`.
5. **Browser — Application Running:** Browser displaying the CampusTrack portal at `http://localhost:5173` or `http://localhost:30173` with user signed in.
