# Stage 1: Build & Test
FROM node:20-alpine AS builder
WORKDIR /usr/src/app
COPY package*.json ./
RUN npm install
COPY . .
RUN npm run build && npm prune --production

# Stage 2: Production Release
FROM node:20-alpine
ENV NODE_ENV=production
WORKDIR /usr/src/app

# Copy only production dependencies and built code
COPY --from=builder /usr/src/app/package*.json ./
COPY --from=builder /usr/src/app/node_modules ./node_modules
COPY --from=builder /usr/src/app/dist ./dist

# Run as non-root user
USER node

# Expose application port
EXPOSE 3000

# Define container health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD node -e "require('http').get('http://localhost:3000/health', (r) => { if (r.statusCode === 200) process.exit(0); else process.exit(1); })"

# Run application
CMD ["node", "dist/index.js"]
