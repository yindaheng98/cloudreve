FROM node:20-alpine AS frontend-builder

WORKDIR /src

RUN apk add --no-cache bash zip

COPY . .

RUN corepack enable \
    && VERSION="0.0.0-master" \
    && chmod +x ./.build/build-assets.sh \
    && ./.build/build-assets.sh "$VERSION"

FROM golang:1.25-alpine AS builder

WORKDIR /src

RUN apk add --no-cache bash

COPY . .
COPY --from=frontend-builder /src/application/statics/assets.zip ./application/statics/assets.zip

RUN VERSION="0.0.0-master" && COMMIT_SHA="unknown" \
    && CGO_ENABLED=0 GOOS=linux go build -a -o /cloudreve \
    -ldflags "-s -w -X 'github.com/cloudreve/Cloudreve/v4/application/constants.BackendVersion=${VERSION}' -X 'github.com/cloudreve/Cloudreve/v4/application/constants.LastCommit=${COMMIT_SHA}'"

FROM alpine:latest

WORKDIR /cloudreve

RUN apk update \
    && apk add --no-cache tzdata vips-tools ffmpeg libreoffice aria2 supervisor font-noto font-noto-cjk libheif libraw-tools\
    && cp /usr/share/zoneinfo/Asia/Shanghai /etc/localtime \
    && echo "Asia/Shanghai" > /etc/timezone \
    && mkdir -p ./data/temp/aria2 \
    && chmod -R 766 ./data/temp/aria2

ENV CR_ENABLE_ARIA2=1 \
    CR_SETTING_DEFAULT_thumb_ffmpeg_enabled=1 \
    CR_SETTING_DEFAULT_thumb_vips_enabled=1 \
    CR_SETTING_DEFAULT_thumb_libreoffice_enabled=1 \
    CR_SETTING_DEFAULT_media_meta_ffprobe=1  \
    CR_SETTING_DEFAULT_thumb_libraw_enabled=1

COPY .build/aria2.supervisor.conf .build/entrypoint.sh ./
COPY --from=builder /cloudreve ./cloudreve

RUN chmod +x ./cloudreve \
    && chmod +x ./entrypoint.sh

EXPOSE 5212 443 6888 6888/udp

VOLUME ["/cloudreve/data"]

ENTRYPOINT ["sh", "./entrypoint.sh"]

