# ONDA - built from the source archive committed next to this file.
FROM node:22-alpine
RUN apk add --no-cache ffmpeg
WORKDIR /app
COPY ["onda-src-v45.tar (2).gz", "/tmp/onda.tgz"]
RUN tar xzf /tmp/onda.tgz --strip-components=1 -C /app && rm /tmp/onda.tgz
ENV PORT=3000
EXPOSE 3000
CMD ["node", "server.mjs"]
