# CampusTrack – Deployment & Operations Manual
**Project:** CampusTrack – Student Attendance and Notification Portal  
**Document:** Local Development, Docker Multi-Container, Kubernetes & CI/CD Deployment  
**Phase:** 9 of SPM / ABL Engineering Lifecycle

---

## 1. Deployment Options Overview

CampusTrack supports three standardized deployment tiers depending on the target environment:

| Deployment Tier | Technology | Port Mapping | Best Suited For |
| :--- | :--- | :--- | :--- |
| **Tier 1: Local Development** | Node.js + Vite Dev Server + MongoDB | Frontend: `5173`<br>Backend: `5000`<br>MongoDB: `27017` | Local development, rapid hot-module reloading, debugging. |
| **Tier 2: Multi-Container Docker** | Docker Compose + Nginx + Mongo 7.0 | Frontend: `5173`<br>Backend: `5000`<br>MongoDB: `27017` | Automated staging, containerized testing, evaluation demonstrations. |
| **Tier 3: Kubernetes Orchestration** | Kubernetes Deployments, Services, PVC | NodePort: `30173` (Web)<br>NodePort: `30500` (API)<br>ClusterIP: `27017` | Production-grade high availability, auto-healing, rolling updates. |

---

## 2. Tier 1: Local Development Setup

### Prerequisites
* Node.js v20+ installed
* MongoDB Community Server 7.0+ or 9.0+ running on `127.0.0.1:27017`

### Steps
1. **Clone the repository:**
   ```powershell
   git clone https://github.com/Shreya1083/Student-Attendance-System.git
   cd Student-Attendance-System
   ```
2. **Setup Backend:**
   ```powershell
   cd server
   copy .env.example .env
   npm install
   npm run seed        # Seeds initial admin, faculty, students, and courses
   npm start           # Launches API on http://localhost:5000
   ```
3. **Setup Frontend:**
   ```powershell
   cd ../client
   copy .env.example .env
   npm install
   npm run dev         # Launches Vite dev server on http://localhost:5173
   ```

---

## 3. Tier 2: Docker Multi-Container Deployment

Multi-container orchestration runs three isolated containers connected over a custom Docker bridge network (`campustrack_network`):
* `campustrack-frontend`: Multi-stage React Vite build served on Nginx 1.27 Alpine.
* `campustrack-backend`: Node.js 20 Alpine API running securely as unprivileged user `node`.
* `campustrack-mongodb`: MongoDB 7.0 with persistent named volume `campustrack_mongodb_data`.

### Steps
1. **Configure Environment:**
   ```powershell
   copy .env.example .env
   ```
2. **Build and Launch Containers:**
   ```powershell
   docker compose up -d --build
   ```
3. **Check Container Status & Health:**
   ```powershell
   docker compose ps
   ```
   All three containers should report `Up (healthy)`.
4. **Access the Application:**
   * Frontend: [http://localhost:5173](http://localhost:5173)
   * Backend Health: [http://localhost:5000/api/v1/health](http://localhost:5000/api/v1/health)
5. **View Logs:**
   ```powershell
   docker compose logs -f
   ```
6. **Teardown (Preserving Database Volume):**
   ```powershell
   docker compose down
   ```

---

## 4. Tier 3: Kubernetes Local Cluster Deployment

Manifests in [k8s/](file:///c:/Users/Shreya%20itagi/OneDrive/Desktop/SPM/Student-Attendance-System/k8s) provide high availability (2 frontend replicas, 2 backend replicas, 1 database replica with persistent storage):

### Prerequisites
* Docker Desktop with Kubernetes enabled OR Minikube.

### Steps
1. **Build and Tag Docker Images:**
   ```powershell
   docker build -t campustrack-frontend:latest ./client
   docker build -t campustrack-backend:latest ./server
   ```
   *(If using Minikube):*
   ```powershell
   minikube image load campustrack-frontend:latest
   minikube image load campustrack-backend:latest
   ```
2. **Apply Kubernetes Manifests:**
   ```powershell
   kubectl apply -f k8s/
   ```
3. **Verify Pods and Services:**
   ```powershell
   kubectl get pods -o wide
   kubectl get svc
   kubectl get pvc
   ```
4. **Access via Port-Forwarding:**
   ```powershell
   kubectl port-forward svc/frontend 5173:80
   kubectl port-forward svc/backend 5000:5000
   ```
   Open [http://localhost:5173](http://localhost:5173) in your browser.
5. **Access via Direct NodePort:**
   * Frontend: `http://localhost:30173`
   * Backend API: `http://localhost:30500/api/v1/health`

---

## 5. Jenkins CI/CD Pipeline Overview

The project includes an enterprise-grade `Jenkinsfile` automating Continuous Integration:

```
+-----------------------------------------------------------------------------------+
|                           Jenkins Declarative Pipeline                            |
+-----------------------------------------------------------------------------------+
  Stage 1: Checkout SCM (Clones main branch from GitHub)
     │
  Stage 2: Install Dependencies (Runs npm ci in both /client and /server)
     │
  Stage 3: Run Automated Tests (Executes test-integration.js & phase4_attendance.test.js)
     │
  Stage 4: Build Frontend (Compiles Vite production bundle into /client/dist)
     │
  Stage 5: Docker Container Build (Builds and verifies frontend & backend Docker images)
     │
  Stage 6: Post-Build Health Notification (Summarizes pipeline success/failure status)
```

To run the pipeline in your local Jenkins server:
1. Create a **New Item** of type **Pipeline** in Jenkins.
2. In the Pipeline configuration, select **Pipeline script from SCM**.
3. Choose **Git**, enter repository URL: `https://github.com/Shreya1083/Student-Attendance-System.git`.
4. Set branch to `*/main` and Script Path to `Jenkinsfile`.
5. Click **Build Now** to execute the complete automated build and test pipeline.
