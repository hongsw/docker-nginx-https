#!/bin/bash

# Let's Encrypt 초기 설정 스크립트
# SSL 인증서 발급 및 Nginx 설정

set -e

# 환경 변수 로드
if [ -f .env ]; then
    export $(cat .env | grep -v '^#' | xargs)
else
    echo "❌ .env 파일이 없습니다. .env.example을 복사하여 .env를 만들고 설정을 입력하세요."
    exit 1
fi

# 필수 변수 확인
if [ -z "$DOMAIN" ] || [ -z "$EMAIL" ]; then
    echo "❌ DOMAIN과 EMAIL 환경 변수가 필요합니다."
    exit 1
fi

echo "🚀 Let's Encrypt 초기화 시작..."
echo "📧 이메일: $EMAIL"
echo "🌐 도메인: $DOMAIN"

# 기존 certbot 데이터 백업
if [ -d "./certbot" ]; then
    echo "📦 기존 certbot 데이터 백업 중..."
    timestamp=$(date +%Y%m%d_%H%M%S)
    mv certbot "certbot_backup_${timestamp}" 2>/dev/null || true
fi

# 디렉토리 생성
echo "📁 디렉토리 생성 중..."
mkdir -p certbot/conf certbot/www nginx/ssl

# Self-signed 임시 인증서 생성 (초기 Nginx 시작용)
echo "🔐 임시 self-signed 인증서 생성 중..."
if [ ! -f nginx/ssl/nginx-selfsigned.crt ]; then
    openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
        -keyout nginx/ssl/nginx-selfsigned.key \
        -out nginx/ssl/nginx-selfsigned.crt \
        -subj "/C=KR/ST=Seoul/L=Seoul/O=Development/CN=${DOMAIN}"
    echo "✅ 임시 인증서 생성 완료"
else
    echo "✅ 임시 인증서가 이미 존재합니다"
fi

# 권장 TLS 파라미터 다운로드
echo "📥 TLS 파라미터 다운로드 중..."
if [ ! -f certbot/conf/options-ssl-nginx.conf ]; then
    curl -s https://raw.githubusercontent.com/certbot/certbot/master/certbot-nginx/certbot_nginx/_internal/tls_configs/options-ssl-nginx.conf \
        > certbot/conf/options-ssl-nginx.conf
fi
if [ ! -f certbot/conf/ssl-dhparams.pem ]; then
    curl -s https://raw.githubusercontent.com/certbot/certbot/master/certbot/certbot/ssl-dhparams.pem \
        > certbot/conf/ssl-dhparams.pem
fi

# Docker Compose로 Nginx 시작
echo "🐳 Nginx 컨테이너 시작 중..."
docker-compose up -d nginx

# Nginx가 시작될 때까지 대기
echo "⏳ Nginx 시작 대기 중..."
sleep 5

# Let's Encrypt 인증서 발급
echo "📜 Let's Encrypt 인증서 발급 중..."
if [ "$STAGING" = "1" ]; then
    staging_arg="--staging"
    echo "⚠️  스테이징 모드: 테스트 인증서를 발급합니다"
else
    staging_arg=""
    echo "✅ 프로덕션 모드: 실제 인증서를 발급합니다"
fi

docker-compose run --rm certbot certonly \
    --webroot \
    --webroot-path=/var/www/certbot \
    --email $EMAIL \
    --agree-tos \
    --no-eff-email \
    $staging_arg \
    -d $DOMAIN \
    ${WWW_DOMAIN:+-d $WWW_DOMAIN}

if [ $? -eq 0 ]; then
    echo "✅ 인증서 발급 완료!"

    # Nginx 설정 업데이트
    echo "🔧 Nginx 설정 업데이트 중..."

    # default.conf에서 Let's Encrypt 인증서 경로 활성화
    sed -i.bak "s|# ssl_certificate /etc/letsencrypt|ssl_certificate /etc/letsencrypt|g" nginx/conf.d/default.conf
    sed -i.bak "s|ssl_certificate /etc/nginx/ssl|# ssl_certificate /etc/nginx/ssl|g" nginx/conf.d/default.conf

    # 도메인 업데이트
    sed -i.bak "s|example.com|$DOMAIN|g" nginx/conf.d/default.conf

    echo "🔄 Nginx 재시작 중..."
    docker-compose restart nginx

    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "✨ 설정 완료!"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    echo "🌐 https://$DOMAIN 로 접속 가능합니다"
    echo "🔄 인증서는 자동으로 갱신됩니다 (12시간마다 확인)"
    echo ""
    echo "📊 상태 확인: docker-compose ps"
    echo "📋 로그 확인: docker-compose logs -f"
    echo ""
else
    echo "❌ 인증서 발급 실패"
    echo ""
    echo "문제 해결:"
    echo "1. 도메인이 이 서버의 IP를 가리키는지 확인"
    echo "2. 포트 80이 열려있는지 확인"
    echo "3. 방화벽 설정 확인"
    echo ""
    exit 1
fi
