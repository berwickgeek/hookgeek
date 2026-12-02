FROM node:20-alpine AS build
WORKDIR /app
COPY package.json package-lock.json* ./
# Force devDependencies install even when the platform injects NODE_ENV=production
# at build time (several PaaS images do).
RUN NODE_ENV=development npm install
COPY tsconfig.json ./
COPY src ./src
RUN npm run build

FROM node:20-alpine
WORKDIR /app
ENV NODE_ENV=production
COPY package.json package-lock.json* ./
RUN npm install --omit=dev
COPY --from=build /app/dist ./dist
COPY --from=build /app/src/db/migrations ./dist/db/migrations
EXPOSE 3100
CMD ["node", "dist/index.js"]