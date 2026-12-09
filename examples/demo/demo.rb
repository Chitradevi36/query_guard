# frozen_string_literal: true

# QueryGuard demo: a tiny Rack app that behaves like a Rails controller.
#
#   gem install activerecord sqlite3
#   ruby -Ilib examples/demo/demo.rb
#
# posts#index has an N+1 and blows its budget; posts#show stays within it.

require "active_record"
require "logger"
require "query_guard"
require "tmpdir"

ENV["RACK_ENV"] = "development"

ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:")
ActiveRecord::Schema.verbose = false
ActiveRecord::Schema.define do
  create_table(:users) { |t| t.string :name }
  create_table(:posts) { |t| t.string :title; t.references :user }
end

class User < ActiveRecord::Base
  has_many :posts
end

class Post < ActiveRecord::Base
  belongs_to :user
end

10.times do |i|
  user = User.create!(name: "User #{i}")
  Post.create!(title: "Post #{i}", user: user)
end

# --- QueryGuard setup (this is what you would put in an initializer) --------
STATS_PATH = File.join(Dir.tmpdir, "query_guard_demo", "stats.json")

QueryGuard.configure do |config|
  config.enabled_environments = %i[development test]
  config.stats_path = STATS_PATH
  config.budget.mode = :log
  config.budget.for("posts#index", count: 5, duration_ms: 200)
  config.budget.for("posts#show", count: 5)
end
QueryGuard::Subscriber.install!(QueryGuard.config)

# --- A fake "controller" ----------------------------------------------------
posts_app = lambda do |env|
  action = env["PATH_INFO"] == "/posts" ? "index" : "show"
  env["action_dispatch.request.parameters"] = { "controller" => "posts", "action" => action }

  if action == "index"
    Post.all.map { |post| post.user.name } # N+1: one user query per post
  else
    Post.find(1).user.name
  end
  [200, {}, ["ok"]]
end

app = QueryGuard::Middleware.new(posts_app, QueryGuard.config)

puts "GET /posts      (budget: 5 queries)"
app.call("PATH_INFO" => "/posts")

puts "GET /posts/1    (budget: 5 queries)"
app.call("PATH_INFO" => "/posts/1")

puts
puts "Stats written to #{STATS_PATH}:"
puts File.read(STATS_PATH)
