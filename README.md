# Docker + Nginx + HTTPS (Let's Encrypt)

Docker Compose를 사용한 Nginx + Certbot(Let's Encrypt) HTTPS 환경입니다.
카카오 클라우드 배포를 위해 최적화되었습니다.

## 📋 특징

- ✅ **자동 HTTPS**: Let's Encrypt를 통한 무료 SSL/TLS 인증서
- ✅ **자동 갱신**: 인증서 자동 갱신 (12시간마다 확인)
- ✅ **Docker Compose**: 간편한 배포 및 관리
- ✅ **보안 강화**: 최신 보안 헤더 및 TLS 설정
- ✅ **성능 최적화**: Gzip 압축, HTTP/2, 캐싱
- ✅ **헬스 체크**: 컨테이너 상태 모니터링
- ✅ **로깅**: 구조화된 로그 (JSON 포맷 지원)

## 🚀 빠른 시작

### 1. 사전 준비

**필수 사항:**
- Docker 및 Docker Compose 설치
- 도메인 이름 (DNS A 레코드가 서버 IP를 가리켜야 함)
- 포트 80, 443 열림

**도메인 DNS 설정:**
```
A 레코드: example.com → 서버 IP 주소
A 레코드: www.example.com → 서버 IP 주소 (선택)
```

### 2. 환경 설정

```bash
# .env 파일 생성
cp .env.example .env

# .env 파일 편집
vim .env
```

**.env 파일 설정:**
```bash
DOMAIN=your-domain.com
WWW_DOMAIN=www.your-domain.com
EMAIL=your-email@example.com
STAGING=1  # 테스트: 1, 프로덕션: 0
```

### 3. 초기 설정 및 인증서 발급

```bash
# 스크립트 실행 권한 부여
chmod +x scripts/*.sh

# Let's Encrypt 초기화 (인증서 발급)
./scripts/init-letsencrypt.sh
```

**초기화 스크립트가 자동으로 수행:**
1. 임시 self-signed 인증서 생성
2. Nginx 컨테이너 시작
3. Let's Encrypt 인증서 발급
4. Nginx 설정 업데이트
5. HTTPS 활성화

### 4. 확인

```bash
# 컨테이너 상태 확인
docker-compose ps

# 로그 확인
docker-compose logs -f

# 브라우저에서 접속
https://your-domain.com
```

## 📁 디렉토리 구조

```
docker-nginx-https/
├── docker-compose.yml           # Docker Compose 설정
├── .env                         # 환경 변수 (생성 필요)
├── .env.example                 # 환경 변수 템플릿
├── .gitignore                   # Git 제외 파일
│
├── nginx/                       # Nginx 설정
│   ├── nginx.conf              # 메인 설정
│   ├── conf.d/                 # 가상 호스트 설정
│   │   └── default.conf        # 기본 사이트 설정
│   └── ssl/                    # 임시 인증서 (자동 생성)
│
├── certbot/                     # Let's Encrypt
│   ├── conf/                   # 인증서 저장 (자동 생성)
│   └── www/                    # ACME 챌린지 (자동 생성)
│
├── www/                         # 웹 콘텐츠
│   └── index.html              # 메인 페이지
│
├── logs/                        # 로그 (자동 생성)
│   └── nginx/
│
├── scripts/                     # 유틸리티 스크립트
│   ├── init-letsencrypt.sh     # 초기 설정
│   └── renew-cert.sh           # 수동 갱신
│
└── README.md                    # 이 파일
```

## 🔧 주요 명령어

### Docker Compose

```bash
# 시작
docker-compose up -d

# 중지
docker-compose down

# 재시작
docker-compose restart

# 로그 확인
docker-compose logs -f nginx
docker-compose logs -f certbot

# 상태 확인
docker-compose ps
```

### 인증서 관리

```bash
# 인증서 수동 갱신
./scripts/renew-cert.sh

# 인증서 정보 확인
docker-compose run --rm certbot certificates

# 테스트 인증서 -> 프로덕션 인증서로 변경
# 1. .env에서 STAGING=0으로 변경
# 2. 기존 인증서 삭제 및 재발급
docker-compose run --rm certbot delete --cert-name your-domain.com
./scripts/init-letsencrypt.sh
```

### Nginx 설정

```bash
# 설정 테스트
docker-compose exec nginx nginx -t

# 설정 리로드 (재시작 없이)
docker-compose exec nginx nginx -s reload

# Nginx 재시작
docker-compose restart nginx
```

## 📊 모니터링

### 헬스 체크

```bash
# HTTP 헬스 체크
curl http://localhost/health

# HTTPS 연결 테스트
curl -I https://your-domain.com

# SSL 인증서 확인
openssl s_client -connect your-domain.com:443 -servername your-domain.com
```

### 로그 분석

```bash
# 실시간 access 로그
tail -f logs/nginx/access.log

# 에러 로그
tail -f logs/nginx/error.log

# JSON 포맷 로그 파싱
tail -f logs/nginx/access.log | jq '.'
```

## 🌐 카카오 클라우드 배포

### 배포 전 체크리스트

- [ ] 환경 변수 설정 (.env)
- [ ] 도메인 DNS 설정
- [ ] 방화벽 규칙 (포트 80, 443)
- [ ] Docker 및 Docker Compose 설치
- [ ] SSL 인증서 발급 테스트 (STAGING=1)

### 배포 단계

#### 1. 인스턴스 생성 (Terraform 사용)

```bash
cd ../kakaocloud-terraform-lab
terraform apply
```

#### 2. 코드 배포

```bash
# 인스턴스에 SSH 접속
ssh -i ~/.ssh/kakaocloud_key ubuntu@<instance-ip>

# Docker 설치
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh
sudo usermod -aG docker $USER

# Docker Compose 설치
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose

# 프로젝트 클론 또는 업로드
git clone <your-repo> docker-nginx-https
cd docker-nginx-https

# 환경 설정
cp .env.example .env
vim .env  # 실제 값 입력

# 초기화 및 시작
./scripts/init-letsencrypt.sh
```

#### 3. 방화벽 설정

카카오 클라우드 콘솔에서 Security Group 규칙 추가:
- HTTP: 0.0.0.0/0 → TCP 80
- HTTPS: 0.0.0.0/0 → TCP 443
- SSH: [your-ip]/32 → TCP 22

#### 4. 모니터링 설정

```bash
# 자동 시작 설정 (시스템 재부팅 시)
sudo crontab -e

# 추가:
@reboot cd /path/to/docker-nginx-https && docker-compose up -d
```

## 🔒 보안 고려사항

### 적용된 보안 기능

1. **HTTPS 강제**: HTTP → HTTPS 자동 리다이렉트
2. **보안 헤더**:
   - X-Frame-Options: SAMEORIGIN
   - X-Content-Type-Options: nosniff
   - X-XSS-Protection: 1; mode=block
   - HSTS (Strict-Transport-Security)
3. **TLS 설정**: TLS 1.2+ 만 허용
4. **서버 토큰 숨김**: Nginx 버전 정보 비공개

### 추가 보안 권장사항

```bash
# 1. SSH 키 기반 인증만 허용
sudo vim /etc/ssh/sshd_config
# PasswordAuthentication no

# 2. Fail2ban 설치 (무차별 대입 공격 방지)
sudo apt install fail2ban

# 3. UFW 방화벽 활성화
sudo ufw allow 22/tcp
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw enable

# 4. 정기적인 업데이트
sudo apt update && sudo apt upgrade -y
docker-compose pull
docker-compose up -d
```

## 🐛 문제 해결

### 인증서 발급 실패

**원인:**
- 도메인 DNS가 서버 IP를 가리키지 않음
- 포트 80이 닫혀있음
- Rate Limit (너무 많은 요청)

**해결:**
```bash
# DNS 확인
nslookup your-domain.com

# 포트 확인
sudo netstat -tlnp | grep :80

# STAGING 모드로 테스트
# .env에서 STAGING=1로 설정 후 재시도
```

### Nginx 시작 실패

```bash
# 설정 파일 문법 확인
docker-compose exec nginx nginx -t

# 로그 확인
docker-compose logs nginx

# 포트 충돌 확인
sudo lsof -i :80
sudo lsof -i :443
```

### 인증서 갱신 실패

```bash
# 수동 갱신 시도
./scripts/renew-cert.sh

# Certbot 로그 확인
docker-compose logs certbot

# 인증서 상태 확인
docker-compose run --rm certbot certificates
```

## 📚 참고 자료

- [Let's Encrypt 공식 문서](https://letsencrypt.org/docs/)
- [Nginx 공식 문서](https://nginx.org/en/docs/)
- [Docker Compose 문서](https://docs.docker.com/compose/)
- [Certbot 문서](https://certbot.eff.org/docs/)

## ⚖️ 라이선스

MIT License

## 🤝 기여

버그 리포트나 기능 제안은 이슈로 등록해주세요!
