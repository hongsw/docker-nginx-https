# Docker Nginx HTTPS Makefile
# 편리한 명령어 단축키

.PHONY: help init up down restart logs status clean backup cert-renew

# 기본 타겟
.DEFAULT_GOAL := help

help: ## 도움말 표시
	@echo "사용 가능한 명령어:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}'

init: ## Let's Encrypt 초기화 및 인증서 발급
	@echo "🚀 Let's Encrypt 초기화..."
	@chmod +x scripts/*.sh
	@./scripts/init-letsencrypt.sh

up: ## 서비스 시작
	@echo "▶️  서비스 시작 중..."
	@docker-compose up -d
	@echo "✅ 서비스 시작 완료"
	@make status

down: ## 서비스 중지
	@echo "⏸️  서비스 중지 중..."
	@docker-compose down
	@echo "✅ 서비스 중지 완료"

restart: ## 서비스 재시작
	@echo "🔄 서비스 재시작 중..."
	@docker-compose restart
	@echo "✅ 재시작 완료"

logs: ## 로그 확인 (실시간)
	@docker-compose logs -f

logs-nginx: ## Nginx 로그만 확인
	@docker-compose logs -f nginx

logs-certbot: ## Certbot 로그만 확인
	@docker-compose logs -f certbot

status: ## 서비스 상태 확인
	@echo "📊 서비스 상태:"
	@docker-compose ps

health: ## 헬스 체크
	@echo "🏥 헬스 체크 중..."
	@curl -f http://localhost/health && echo "✅ HTTP OK" || echo "❌ HTTP Failed"
	@curl -fk https://localhost/ && echo "✅ HTTPS OK" || echo "❌ HTTPS Failed"

cert-info: ## 인증서 정보 확인
	@docker-compose run --rm certbot certificates

cert-renew: ## 인증서 수동 갱신
	@echo "🔄 인증서 갱신 중..."
	@./scripts/renew-cert.sh

backup: ## 백업 생성
	@echo "💾 백업 생성 중..."
	@mkdir -p backups
	@tar -czf backups/backup_$$(date +%Y%m%d_%H%M%S).tar.gz certbot/ nginx/ www/ .env
	@echo "✅ 백업 완료"

clean: ## 임시 파일 및 로그 정리
	@echo "🧹 정리 중..."
	@rm -rf logs/nginx/*.log
	@docker-compose down -v
	@echo "✅ 정리 완료"

test: ## 설정 테스트
	@echo "🧪 Nginx 설정 테스트..."
	@docker-compose exec nginx nginx -t

reload: ## Nginx 설정 리로드
	@echo "🔄 Nginx 리로드..."
	@docker-compose exec nginx nginx -s reload
	@echo "✅ 리로드 완료"

shell-nginx: ## Nginx 컨테이너 쉘 접속
	@docker-compose exec nginx sh

ps: ## Docker 프로세스 확인
	@docker-compose ps

stats: ## 리소스 사용량 확인
	@docker stats --no-stream

env: ## 환경 변수 설정 (.env 생성)
	@if [ ! -f .env ]; then \
		cp .env.example .env; \
		echo "✅ .env 파일 생성 완료. 편집하여 설정하세요."; \
	else \
		echo "⚠️  .env 파일이 이미 존재합니다."; \
	fi
