# Stage 1: minify the page
FROM node:22-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY index.html app.js style.css ./
RUN npm run build

# Stage 2: serve it. Alpine's own Nginx package gets security fixes soonest.
FROM alpine:3.24
RUN apk upgrade --no-cache && apk add --no-cache nginx \
  && sed -i '/^user /d' /etc/nginx/nginx.conf \
  && ln -sf /dev/stdout /var/log/nginx/access.log \
  && ln -sf /dev/stderr /var/log/nginx/error.log \
  && chown -R nginx:nginx /var/lib/nginx /run/nginx /var/log/nginx
USER nginx
COPY nginx.conf /etc/nginx/http.d/default.conf
COPY --from=build /app/dist/ /usr/share/nginx/html/
EXPOSE 8080
HEALTHCHECK --interval=10s --timeout=3s --retries=5 CMD wget -qO- http://127.0.0.1:8080/ || exit 1
CMD ["nginx", "-g", "daemon off;"]
