# 환경 변수 설정 방법

프로젝트를 실행하려면 `.env.local` 파일을 생성하고 다음 환경 변수들을 설정해야 합니다.

## .env.local 파일 생성 방법

1. 프로젝트 루트 디렉토리(`E:\wiki\auction`)에 `.env.local` 파일을 생성합니다.

2. 아래 내용을 복사하여 `.env.local` 파일에 붙여넣고 실제 값들을 입력하세요:

```env
# Discord OAuth 설정
DISCORD_CLIENT_ID=your_discord_client_id
DISCORD_CLIENT_SECRET=your_discord_client_secret
NEXTAUTH_URL=http://localhost:3000
NEXTAUTH_SECRET=your_nextauth_secret

# Supabase 설정 (기존 길드2 데이터베이스 사용)
NEXT_PUBLIC_SUPABASE_URL=your_supabase_url
NEXT_PUBLIC_SUPABASE_ANON_KEY=your_supabase_anon_key
# Supabase Dashboard > Project Settings > API Keys의 Secret key 권장
SUPABASE_SECRET_KEY=your_supabase_secret_key
# 레거시 프로젝트는 아래 키도 지원합니다. 둘 중 하나만 설정하세요.
# SUPABASE_SERVICE_ROLE_KEY=your_supabase_service_role_key

# Pusher 설정
NEXT_PUBLIC_PUSHER_APP_KEY=your_pusher_app_key
PUSHER_APP_ID=your_pusher_app_id
PUSHER_SECRET=your_pusher_secret
PUSHER_CLUSTER=your_pusher_cluster

# Google Sheets 낙찰 합계 연동 (서버 전용)
# 다른 스프레드시트로 바꿀 때만 설정 (현재 대상 문서 ID는 코드에 지정됨)
# GOOGLE_SHEETS_SPREADSHEET_ID=your_spreadsheet_id
GOOGLE_SERVICE_ACCOUNT_EMAIL=your-service-account@your-project.iam.gserviceaccount.com
GOOGLE_SERVICE_ACCOUNT_PRIVATE_KEY="-----BEGIN PRIVATE KEY-----\\n...\\n-----END PRIVATE KEY-----\\n"
```

## 원본 프로젝트에서 값 복사하기

원본 프로젝트(`E:\wiki\auction`)의 `.env.local` 파일에서 값들을 복사할 수 있습니다:
1. 파일 탐색기에서 `E:\wiki\auction\.env.local` 파일을 열어보세요
2. 값을 복사하여 새 프로젝트의 `.env.local`에 붙여넣으세요

## 주의사항

- `NEXTAUTH_SECRET`는 새로 생성해야 합니다. 다음 명령어로 생성할 수 있습니다:
  ```
  openssl rand -base64 32
  ```
  
- 기존 Supabase 데이터베이스를 사용하므로 Supabase 관련 값들은 동일하게 사용하면 됩니다.
- `SUPABASE_SECRET_KEY`와 `SUPABASE_SERVICE_ROLE_KEY`는 서버 전용입니다. 이름 앞에 `NEXT_PUBLIC_`을 붙이거나 브라우저 코드에 넣으면 안 됩니다.
- Pusher 설정도 동일하게 사용하면 됩니다.
- Google Sheets 서비스 계정 이메일과 비공개 키는 서버 전용입니다. 세 값 모두 배포 환경에도 등록하고 대상 스프레드시트를 서비스 계정 이메일에 `편집자`로 공유해야 합니다.
- 세계수 낙찰 합계는 `세계수!M2`, 크랙 낙찰 합계는 `크랙!M2`에 수수료를 차감하지 않은 총 낙찰 금액으로 덮어씁니다.

## 프로젝트 실행

환경 변수 설정 후:
```bash
npm run dev
```




























