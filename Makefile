STUDIO ?= $(HOME)/works/caanoo
GAME := blaze-storm
run level-run: export STUDIO_ES=1
run level-run: export STUDIO_STATIC=prefer
# SDL must not bind a second GL context while the game uses EGL.
run level-run: export SDL_RENDER_DRIVER=software
run level-run: export SDL_FRAMEBUFFER_ACCELERATION=0
run level-run: export SDL12COMPAT_OPENGL_SCALING=0
run level-run: export SDL12COMPAT_WINDOW_SCALING?=3
run level-run: export SDL12COMPAT_SCALE_METHOD=nearest
include $(STUDIO)/runtime/iso/content.mk

.PHONY: link-package deploy deploy-only redeploy
link-package: package
	python3 tools/link_package.py

deploy deploy-only: link-package
	python3 "$(STUDIO)/scripts/dumlet_link.py" --app blaze-storm $(if $(filter deploy-only,$@),--no-start) dist/link.zip

redeploy:
	python3 "$(STUDIO)/scripts/dumlet_link.py" --app blaze-storm dist/link.zip
