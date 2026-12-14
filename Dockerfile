FROM ruby:3.1.7-bookworm

# webpacker 5（webpack 4）は Node 17 以降の OpenSSL 3 で動かないため旧方式を許可する
ENV NODE_OPTIONS=--openssl-legacy-provider

RUN apt-get update -y && \
    apt-get install default-mysql-client nodejs npm vim graphviz -y && \
    npm uninstall yarn -g && \
    npm install yarn -g -y

# ルート直下にwebappという名前で作業ディレクトリを作成（コンテナ内のアプリケーションディレクトリ）
RUN mkdir /webapp
WORKDIR /webapp

# ホストのGemfileとGemfile.lockをコンテナにコピー
ADD Gemfile /webapp/Gemfile
ADD Gemfile.lock /webapp/Gemfile.lock

# bundle installの実行
RUN bundle install -j4

# ホストのアプリケーションディレクトリ内をすべてコンテナにコピー
ADD . /webapp

# アセットのプリコンパイル
RUN yarn install --frozen-lockfile \
 && SECRET_KEY_BASE=placeholder RAILS_ENV=production bundle exec rails assets:precompile \
 && yarn cache clean \
 && rm -rf node_modules tmp/cache

EXPOSE 3000

CMD bash -c "rm -f tmp/pids/server.pid && bundle exec puma -C config/puma.rb"

