Rails.application.routes.draw do
  # ---- Root（どちらか1つだけ）----
  root "home#index"
  # root "daily_reports#index"  # ←日報をトップにしたい場合はこっちにして、上の行を消す/コメントアウト

  # ---- インポート ----
  # /imports を踏んだら /imports/new へ誘導（ブックマーク互換）
  get "/imports", to: redirect("/imports/new")
  resources :imports, only: %i[new create] do
    collection { get :summary }
  end

  # ---- 社員 ----
  resources :employees, only: %i[index show]

  # ---- 日報（既存ならそのまま）----
  resources :daily_reports

  # ---- ヘルスチェック / PWA ----
  get "up" => "rails/health#show", as: :rails_health_check
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
end

