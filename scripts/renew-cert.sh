#!/bin/bash

# Let's Encrypt 인증서 수동 갱신 스크립트

set -e

echo "🔄 인증서 갱신 시작..."

# Certbot으로 인증서 갱신
docker-compose run --rm certbot renew

# 갱신 성공 시 Nginx 재시작
if [ $? -eq 0 ]; then
    echo "✅ 인증서 갱신 완료"
    echo "🔄 Nginx 재시작 중..."
    docker-compose restart nginx
    echo "✅ 완료!"
else
    echo "❌ 인증서 갱신 실패"
    exit 1
fi
