# 📱 NeuroTrack - Parkinson's Disease Detection Mobile Application

![Flutter](https://img.shields.io/badge/Framework-Flutter-02569B)
![Dart](https://img.shields.io/badge/Language-Dart-0175C2)
![FastAPI](https://img.shields.io/badge/API-FastAPI-009688)
![Supabase](https://img.shields.io/badge/Database-Supabase-green)
![AI](https://img.shields.io/badge/Healthcare-AI-purple)

---

# 📖 Overview

NeuroTrack is a cross-platform mobile application developed using Flutter and Dart that serves as the frontend interface for the NeuroTrack AI Parkinson's Disease Detection System.

The application enables patients to perform various neurological assessments, upload test data, monitor their health progress, and receive Parkinson's disease risk predictions powered by the NeuroTrack AI backend.

Through an intuitive and user-friendly interface, NeuroTrack makes advanced neurological screening accessible from mobile devices while maintaining a seamless connection with the FastAPI-powered AI backend.

---

# 🎯 Objectives

- Provide an accessible platform for Parkinson's disease screening.
- Enable patients to perform assessments remotely.
- Visualize assessment results and risk scores.
- Connect users with AI-powered disease prediction services.
- Track patient progress over time.
- Improve awareness and early detection of Parkinson's disease.

---

# ✨ Key Features

## 👤 User Authentication

- User Registration
- Secure Login
- Password Recovery
- Session Management
- Profile Management

---

## 🧠 Parkinson's Assessment System

The application allows users to complete four major neurological assessments:

### ✍️ Spiral Drawing Test

Users can:

- Draw spirals directly within the application.
- Submit drawings for analysis.
- View motor function assessment results.

---

### 🎤 Voice Analysis Test

Users can:

- Record voice samples.
- Upload voice recordings.
- Receive voice-based Parkinson's risk analysis.

---

### ✋ Tremor Analysis Test

Users can:

- Perform tremor assessment activities.
- Submit movement data.
- Receive tremor severity analysis.

---

### 🚶 Gait Analysis Test

Users can:

- Upload gait recordings.
- Perform walking assessments.
- View gait evaluation results.

---

## 📊 Assessment Dashboard

Users can view:

- Spiral Test Results
- Voice Test Results
- Tremor Test Results
- Gait Test Results
- Historical Assessments
- Progress Tracking

---

## 📈 Risk Analysis

The application displays:

- Individual Test Scores
- Overall Risk Score
- AI Prediction Results
- Assessment Reports

---

## 🔔 Notifications

- Assessment Reminders
- Result Notifications
- System Updates
- Appointment Alerts

---

## ☁️ Backend Integration

The mobile application communicates with:

- NeuroTrack AI Backend (FastAPI)
- Supabase Database
- Authentication Services
- Assessment APIs

---

# 🏗️ Technology Stack

## Mobile Development

- Flutter
- Dart

## Backend Integration

- FastAPI REST APIs
- JSON APIs

## Database

- Supabase PostgreSQL

## Authentication

- JWT Authentication

## State Management

- Provider / Riverpod

## Networking

- HTTP Package
- Dio

---

# 📱 Application Modules

## Authentication Module

- Login
- Registration
- Forgot Password
- User Verification

---

## Assessment Module

- Spiral Analysis
- Voice Analysis
- Tremor Analysis
- Gait Analysis

---

## Dashboard Module

- Assessment History
- Risk Monitoring
- Progress Tracking

---

## Profile Module

- User Information
- Assessment Summary
- Account Settings

---

## Reports Module

- Prediction Reports
- Assessment Results
- Historical Data

---

# 🚀 Installation

## Clone Repository

```bash
git clone https://github.com/yourusername/neurotrack-frontend.git
cd neurotrack-frontend
```

---

## Install Dependencies

```bash
flutter pub get
```

---

## Configure Environment Variables

Create environment configuration:

```env
API_BASE_URL=https://your-fastapi-server.com
SUPABASE_URL=your_supabase_url
SUPABASE_ANON_KEY=your_supabase_key
```

---

## Run Application

### Android

```bash
flutter run
```

### Web

```bash
flutter run -d chrome
```

### Release Build

```bash
flutter build apk --release
```

---

# 🔗 Backend Integration

The mobile application communicates with NeuroTrack AI APIs for:

- Authentication
- Patient Management
- Spiral Analysis
- Voice Analysis
- Tremor Analysis
- Gait Analysis
- Prediction Generation
- Assessment History

---

# 📊 User Workflow

### Step 1

User creates an account.

### Step 2

User logs into the application.

### Step 3

User completes neurological assessments.

### Step 4

Assessment data is sent to NeuroTrack AI Backend.

### Step 5

Machine Learning models analyze the data.

### Step 6

Prediction results are generated.

### Step 7

Results are displayed on the dashboard.

### Step 8

User monitors progress over time.

---

# 🔒 Security Features

- JWT Authentication
- Secure API Communication
- Protected Routes
- Session Management
- Data Validation
- Secure Storage

---

# 📸 Screenshots

Add screenshots of:

- Splash Screen
- Login Screen
- Registration Screen
- Dashboard
- Spiral Drawing Test
- Voice Analysis Screen
- Tremor Assessment Screen
- Gait Assessment Screen
- Results Dashboard
- Profile Screen

Example:

```markdown
![Login Screen](screenshots/login.png)

![Dashboard](screenshots/dashboard.png)

![Assessment](screenshots/assessment.png)

![Results](screenshots/results.png)
```

---

# 🔮 Future Enhancements

- Real-Time Assessment Monitoring
- AI Chat Assistant
- Doctor Portal Integration
- Wearable Device Integration
- Telemedicine Support
- Voice Assistant
- Multi-Language Support
- Cloud Synchronization

---

# 🏆 Project Outcomes

- Accessible neurological screening.
- Mobile-based Parkinson's disease assessment.
- Real-time AI-powered predictions.
- Improved healthcare accessibility.
- Early detection support.

---

# 👨‍💻 Developed Using

- Flutter
- Dart
- FastAPI
- Supabase
- PostgreSQL
- REST APIs
- JWT Authentication

---

# 📄 License

This project is developed for educational, research, and healthcare innovation purposes.

---

# 📱 About NeuroTrack

NeuroTrack is a mobile healthcare application that brings AI-powered Parkinson's disease detection directly to users through a modern Flutter-based interface. By integrating advanced neurological assessments with Machine Learning predictions, NeuroTrack aims to support early diagnosis, continuous monitoring, and improved healthcare accessibility.

> "Empowering early neurological assessment through mobile technology and artificial intelligence."
