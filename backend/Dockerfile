# Dockerfile for Family Hub backend (Node.js)
# Optimized for deployment on Render.com or similar platforms

FROM node:18-alpine

# Create app directory
WORKDIR /usr/src/app

# Install dependencies (use package-lock.json if present)
COPY package*.json ./
RUN npm ci --production --silent

# Copy application sources
COPY . .

# Use production environment
ENV NODE_ENV=production

# Port is provided by the platform (Render sets $PORT)
EXPOSE 3000

# Start the app
CMD ["node", "server.js"]
