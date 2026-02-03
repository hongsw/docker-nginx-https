# 카카오 클라우드 배포 가이드

Docker Nginx HTTPS 환경을 카카오 클라우드에 배포하는 상세 가이드입니다.

## 📋 배포 아키텍처

```
┌─────────────────────────────────────────────────────────┐
│                    Internet                              │
└───────────────────┬─────────────────────────────────────┘
                    │
                    ▼
┌─────────────────────────────────────────────────────────┐
│              KakaoCloud VPC                              │
│  ┌───────────────────────────────────────────────────┐  │
│  │           Public Subnet                           │  │
│  │  ┌────────────────┐        ┌─────────────────┐  │  │
│  │  │  Load Balancer │───────▶│   Instance      │  │  │
│  │  │   (Optional)   │        │  Docker Nginx   │  │  │
│  │  │                │        │  + HTTPS        │  │  │
│  │  └────────────────┘        └─────────────────┘  │  │
│  │       │                           │              │  │
│  │       │  Port: 80, 443           │              │  │
│  │       ▼                           ▼              │  │
│  │  Security Group              Public IP           │  │
│  └───────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────┘
```

## 🚀 단계별 배포 프로세스

### Phase 1: 인프라 준비

#### 1-1. Terraform으로 리소스 생성

```bash
cd ../kakaocloud-terraform-lab

# .env 파일 확인
source .env

# VPC 및 네트워크 생성
terraform init
terraform plan
terraform apply
```

**생성될 리소스:**
- VPC
- Public Subnet
- Security Group (HTTP, HTTPS, SSH)
- Instance (Ubuntu 22.04 LTS)
- Public IP

#### 1-2. DNS 설정

도메인 DNS 레코드 추가:
```
A 레코드: your-domain.com → [인스턴스 공인 IP]
A 레코드: www.your-domain.com → [인스턴스 공인 IP]
```

**DNS 전파 확인:**
```bash
# 로컬에서 확인
nslookup your-domain.com

# 또는
dig your-domain.com
```

### Phase 2: 서버 환경 구성

#### 2-1. SSH 접속

```bash
# Terraform output에서 IP 확인
terraform output instance_public_ip

# SSH 접속
ssh -i ~/.ssh/kakaocloud_key ubuntu@<instance-ip>
```

#### 2-2. 시스템 업데이트

```bash
# 패키지 업데이트
sudo apt update
sudo apt upgrade -y

# 필수 패키지 설치
sudo apt install -y curl git vim htop net-tools
```

#### 2-3. Docker 설치

```bash
# Docker 설치 스크립트
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh

# 현재 사용자를 docker 그룹에 추가
sudo usermod -aG docker $USER

# 재로그인 또는 그룹 적용
newgrp docker

# Docker 버전 확인
docker --version
```

#### 2-4. Docker Compose 설치

```bash
# Docker Compose 설치
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose

# 실행 권한 부여
sudo chmod +x /usr/local/bin/docker-compose

# 버전 확인
docker-compose --version
```

### Phase 3: 애플리케이션 배포

#### 3-1. 코드 배포

**방법 1: Git Clone (추천)**
```bash
# Git 저장소 클론
git clone https://github.com/your-username/docker-nginx-https.git
cd docker-nginx-https
```

**방법 2: SCP로 파일 전송**
```bash
# 로컬에서 실행
scp -i ~/.ssh/kakaocloud_key -r docker-nginx-https ubuntu@<instance-ip>:~/

# 인스턴스에서
cd ~/docker-nginx-https
```

**방법 3: rsync 사용**
```bash
rsync -avz -e "ssh -i ~/.ssh/kakaocloud_key" \
    ./docker-nginx-https/ ubuntu@<instance-ip>:~/docker-nginx-https/
```

#### 3-2. 환경 설정

```bash
# .env 파일 생성
cp .env.example .env

# 환경 변수 편집
vim .env
```

**.env 설정 예시:**
```bash
DOMAIN=your-domain.com
WWW_DOMAIN=www.your-domain.com
EMAIL=admin@your-domain.com
HTTP_PORT=80
HTTPS_PORT=443
STAGING=1  # 처음에는 테스트 모드
TZ=Asia/Seoul
```

#### 3-3. 방화벽 설정 확인

```bash
# UFW 방화벽 설정 (Ubuntu)
sudo ufw allow 22/tcp    # SSH
sudo ufw allow 80/tcp    # HTTP
sudo ufw allow 443/tcp   # HTTPS
sudo ufw enable

# 상태 확인
sudo ufw status
```

#### 3-4. Let's Encrypt 초기화

```bash
# 스크립트 실행 권한 확인
chmod +x scripts/*.sh

# 초기 설정 및 인증서 발급
./scripts/init-letsencrypt.sh
```

**예상 출력:**
```
🚀 Let's Encrypt 초기화 시작...
📧 이메일: admin@your-domain.com
🌐 도메인: your-domain.com
📁 디렉토리 생성 중...
🔐 임시 self-signed 인증서 생성 중...
✅ 임시 인증서 생성 완료
📥 TLS 파라미터 다운로드 중...
🐳 Nginx 컨테이너 시작 중...
⏳ Nginx 시작 대기 중...
📜 Let's Encrypt 인증서 발급 중...
⚠️  스테이징 모드: 테스트 인증서를 발급합니다
✅ 인증서 발급 완료!
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✨ 설정 완료!
```

#### 3-5. 프로덕션 인증서로 전환

테스트 완료 후:

```bash
# .env에서 STAGING=0으로 변경
vim .env

# 기존 테스트 인증서 삭제
docker-compose run --rm certbot delete --cert-name your-domain.com

# 프로덕션 인증서 발급
./scripts/init-letsencrypt.sh
```

### Phase 4: 검증 및 모니터링

#### 4-1. 서비스 확인

```bash
# 컨테이너 상태
docker-compose ps

# 로그 확인
docker-compose logs -f nginx

# HTTPS 접속 테스트
curl -I https://your-domain.com

# SSL 인증서 확인
echo | openssl s_client -connect your-domain.com:443 -servername your-domain.com 2>/dev/null | openssl x509 -noout -dates
```

#### 4-2. 헬스 체크

```bash
# HTTP 헬스 체크
curl http://localhost/health

# HTTPS 헬스 체크
curl https://your-domain.com/
```

#### 4-3. 브라우저 테스트

1. `https://your-domain.com` 접속
2. 자물쇠 아이콘 확인
3. 인증서 정보 확인

### Phase 5: 운영 설정

#### 5-1. 자동 시작 설정

```bash
# Docker 서비스 자동 시작
sudo systemctl enable docker

# 시스템 재부팅 시 자동 실행
# crontab 편집
crontab -e

# 다음 줄 추가
@reboot cd /home/ubuntu/docker-nginx-https && /usr/local/bin/docker-compose up -d
```

#### 5-2. 로그 로테이션

```bash
# 로그 로테이션 설정
sudo vim /etc/logrotate.d/docker-nginx

# 내용:
/home/ubuntu/docker-nginx-https/logs/nginx/*.log {
    daily
    rotate 14
    compress
    delaycompress
    notifempty
    missingok
    sharedscripts
    postrotate
        docker-compose -f /home/ubuntu/docker-nginx-https/docker-compose.yml restart nginx > /dev/null 2>&1 || true
    endscript
}
```

#### 5-3. 모니터링 설정

```bash
# 시스템 모니터링
sudo apt install -y htop iotop nethogs

# Docker 리소스 모니터링
docker stats

# 디스크 사용량 모니터링
df -h
du -sh docker-nginx-https/*
```

#### 5-4. 백업 설정

```bash
# 백업 스크립트 생성
vim scripts/backup.sh
```

**backup.sh:**
```bash
#!/bin/bash
BACKUP_DIR="/home/ubuntu/backups"
DATE=$(date +%Y%m%d_%H%M%S)

mkdir -p $BACKUP_DIR

# 인증서 백업
tar -czf $BACKUP_DIR/certbot_${DATE}.tar.gz certbot/conf

# 설정 파일 백업
tar -czf $BACKUP_DIR/config_${DATE}.tar.gz nginx/ .env

# 웹 콘텐츠 백업
tar -czf $BACKUP_DIR/www_${DATE}.tar.gz www/

# 7일 이상 된 백업 삭제
find $BACKUP_DIR -name "*.tar.gz" -mtime +7 -delete

echo "✅ 백업 완료: $BACKUP_DIR"
```

```bash
# 실행 권한
chmod +x scripts/backup.sh

# 매일 자동 백업 (crontab)
crontab -e

# 추가:
0 3 * * * /home/ubuntu/docker-nginx-https/scripts/backup.sh >> /home/ubuntu/backups/backup.log 2>&1
```

## 🔧 고급 설정

### 로드 밸런서 추가 (선택)

카카오 클라우드 로드 밸런서를 추가하여 고가용성 구성:

```hcl
# Terraform 설정
resource "kakaocloud_load_balancer" "web" {
  name = "web-lb"
  type = "application"
}

resource "kakaocloud_load_balancer_listener" "https" {
  load_balancer_id = kakaocloud_load_balancer.web.id
  port             = 443
  protocol         = "HTTPS"
}
```

### 오토 스케일링 (선택)

```bash
# 여러 인스턴스로 확장
# Load Balancer에 인스턴스 추가
```

## 📊 운영 체크리스트

### 일일 체크

- [ ] 서비스 상태 확인 (`docker-compose ps`)
- [ ] 로그 확인 (`docker-compose logs`)
- [ ] 디스크 사용량 확인 (`df -h`)

### 주간 체크

- [ ] 시스템 업데이트 (`sudo apt update && sudo apt upgrade`)
- [ ] Docker 이미지 업데이트 (`docker-compose pull`)
- [ ] 백업 확인

### 월간 체크

- [ ] 인증서 만료일 확인
- [ ] 보안 패치 적용
- [ ] 성능 모니터링 분석

## 🐛 트러블슈팅

### 인증서 발급 실패

```bash
# Rate Limit 확인
# Let's Encrypt는 시간당 5개, 주간 50개 제한

# 해결: STAGING 모드로 테스트
STAGING=1 ./scripts/init-letsencrypt.sh
```

### 포트 접속 불가

```bash
# Security Group 확인
# 카카오 클라우드 콘솔에서 확인

# 방화벽 확인
sudo ufw status

# 포트 리스닝 확인
sudo netstat -tlnp | grep :443
```

### Docker 컨테이너 재시작 반복

```bash
# 로그 확인
docker-compose logs nginx

# 설정 테스트
docker-compose exec nginx nginx -t

# 리소스 확인
docker stats
```

## 📚 참고 자료

- [카카오 클라우드 문서](https://docs.kakaocloud.com/)
- [Let's Encrypt Rate Limits](https://letsencrypt.org/docs/rate-limits/)
- [Docker 보안 Best Practices](https://docs.docker.com/engine/security/)

## 🔄 업데이트 및 유지보수

### 애플리케이션 업데이트

```bash
# Git pull (코드 변경 시)
git pull origin main

# Docker 이미지 업데이트
docker-compose pull

# 재시작
docker-compose up -d
```

### 롤백

```bash
# 이전 버전으로 롤백
git checkout <previous-commit>
docker-compose up -d
```

---

**배포 완료!** 🎉

문제가 발생하면 로그를 확인하고 문제 해결 섹션을 참고하세요.
