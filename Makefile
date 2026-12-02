COMPOSE		= docker compose -f ./srcs/docker-compose.yml
DATA_DIR	= /home/maaugust/data

all: up

up:
	@mkdir -p $(DATA_DIR)/mariadb $(DATA_DIR)/wordpress
	$(COMPOSE) up -d --build

down:
	$(COMPOSE) down

start:
	$(COMPOSE) start

stop:
	$(COMPOSE) stop

status:
	$(COMPOSE) ps

logs:
	$(COMPOSE) logs -f

clean:
	$(COMPOSE) down --rmi all --remove-orphans

fclean: clean
	$(COMPOSE) down -v
	docker system prune -af --volumes
	doas rm -rf $(DATA_DIR)

re: fclean all

.PHONY: all up down start stop status logs clean fclean re
