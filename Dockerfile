FROM node:22-alpine

WORKDIR /app

COPY package.json ./
COPY index.html app.html ./
COPY server ./server

ENV NODE_ENV=production
ENV PORT=5000

EXPOSE 5000

CMD ["node", "server/server.js"]
