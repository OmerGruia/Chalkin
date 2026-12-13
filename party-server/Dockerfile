FROM oven/bun:1.2-alpine AS runtime
WORKDIR /app

COPY package.json tsconfig.json ./
RUN bun install --production

COPY src ./src

ENV PORT=8787
EXPOSE 8787

CMD ["bun", "run", "src/index.ts"]
