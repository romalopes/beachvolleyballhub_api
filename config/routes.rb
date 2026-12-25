Rails.application.routes.draw do
  resource :session
  resource :registration, only: %i[new create]
  resources :passwords, param: :token
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # UI routes (server-rendered, Hotwire)
  root "home#index"
  get "skills", to: "skills#index"
  get "skills/:id", to: "skills#show", as: :skill
  get "drills", to: "drills#index"
  get "drills/:id", to: "drills#show", as: :drill
  get "videos", to: "videos#index"
  get "training", to: "training_sessions#index"
  get "training/:id", to: "training_sessions#show", as: :training_session
  get "schedule", to: "schedule#index"
  get "account", to: "accounts#show", as: :account
  patch "account", to: "accounts#update"
  patch "account/password", to: "accounts#update_password", as: :account_password

  # Admin
  namespace :admin do
    get "users", to: "users#index"
    post "users/:id/roles", to: "users#add_role", as: :user_add_role
    delete "users/:id/roles/:role", to: "users#remove_role", as: :user_remove_role
    resources :users, only: %i[index create]

    # Admin Settings CRUD (server-rendered views)
    get "settings", to: "dashboard#index", as: :settings
    resources :skills
    resources :disciplines
    resources :drills
  end

  # API routes
  namespace :api, defaults: { format: :json } do
    namespace :v1 do
      # Country catalogue: public read for selects; admin CRUD for the
      # /settings/countries page.
      get "countries", to: "countries#index"

      namespace :admin do
        resources :countries, only: [ :index, :create, :update, :destroy ]
      end

      # Subscription catalogue and billing (IDENTITY-116)
      #
      # The catalogue is public: the pricing page must render for visitors. Every
      # billing action is authenticated and owner-scoped inside the controller.
      resources :subscriptions, only: :index

      namespace :billing do
        resource :status, only: :show, controller: "status"
        resource :checkout, only: :create, controller: "checkouts"
        resource :portal, only: :create, controller: "portals"
        resources :history, only: :index, controller: "histories"
        post "change_subscription", to: "changes#create", as: :change_subscription
      end

      # Stripe server-to-server webhook. Signature verification is the
      # authentication; the controller opts out of user auth and the test gate.
      namespace :webhooks do
        post "stripe", to: "stripe#create"
      end

      # Auth endpoints (JSON for the React SPA)
      post "registrations", to: "registrations#create"
      post "sessions", to: "sessions#create"
      delete "sessions", to: "sessions#destroy"
      get "me", to: "me#show"
      # Public "is this email registered?" probe for the hire-analysis flow
      # (IDENTITY-265): drives the login / create-account / guest prompt.
      get "email_check", to: "email_checks#show"

      # The signed-in account's notifications (IDENTITY-249). Scoped to the
      # caller's account; the collection members are the badge count and the
      # bulk read action, while a single row is marked read individually.
      resources :notifications, only: [ :index ] do
        collection do
          get :unread_count
          patch :mark_all_read
        end
        member do
          patch :mark_read
        end
      end
      resource :notification_preferences, only: %i[show update]

      resource :weather_advisor_preference, only: %i[show update destroy]

      get "health", to: "health#index"
      get "health/detailed", to: "health#detailed"

      # Public read of the appearance preferences users may select (admin
      # curates the allowed subset on the Configuration page).
      get "appearance", to: "appearance#show"

      # Weather endpoint
      get "weather", to: "weather#show"

      # Weather share endpoints
      resources :weather_shares, only: [:create, :destroy], param: :public_token do
        member do
          get :metadata
        end
      end

      # Geocoding endpoint (SPA home search resolves free-text queries to
      # coordinates so the weather forecast can follow the searched place)
      get "geocode", to: "geocoding#show"

      # Public contact form (IDENTITY-259). `create` is anonymous; `options`
      # publishes the supported categories. The inbox that can read a message
      # body lives in the `admin` namespace below — never here.
      resources :contact_messages, only: [ :create ] do
        collection do
          get :options
        end
      end

      # Health diagnostics send-test-email tool (Issue 226): read-only config
      # plus a manual, admin-only POST that delivers a one-off message whose
      # subject/body embed the effectively used transport.
      get "health/email/transport", to: "health#email_transport"
      post "health/email/test", to: "health#send_test_email"

      # Admin-only diagnostic: creates one real in-app notification for the
      # caller so the header bell can be seen to update (IDENTITY-249).
      post "health/notifications/test", to: "health#send_test_notification"

      # Private test-access gate (see TestAccessToken): password -> signed
      # token; token verification for the SPA on boot.
      post "test_access", to: "test_access#create"
      get "test_access", to: "test_access#show"
      post "passwords", to: "passwords#create"
      put "passwords/:token", to: "passwords#update"

      # Email verification flow (§3). Available only when EmailVerification.require?
      # is true at runtime — the controller/service already guards this, but the
      # routes are always present so the SPA can call them unconditionally.
      get "email-verifications/:token", to: "email_verifications#show"
      post "email-verifications/resend", to: "email_verifications_resend#create"

      resources :disciplines
      resources :skills do
        # Videos attached to a Skill; the reference target comes from the
        # nested URL. See VideoReferencesController.
        resources :video_references, only: %i[create update destroy]
      end
      resources :drills do
        # Videos attached to a Drill; same contract as for skills.
        resources :video_references, only: %i[create update destroy]
      end
      resources :training_sessions do
        # Videos attached to a TrainingSession (e.g. a session recording);
        # same contract as for drills and skills.
        resources :video_references, only: %i[create update destroy]
      end
      resources :drill_skills
      resources :video_categories, only: [ :index, :show ]
      namespace :admin do
        # index is used by the SPA settings pages (usage counts per category).
        # reorder persists the drag-and-drop order.
        resources :video_categories, only: [ :index, :create, :update, :destroy ] do
          collection { patch :reorder }
        end
      end

      resources :video_tags, only: [ :index, :show ]
      namespace :admin do
        # index is used by the SPA settings pages (usage counts per tag).
        # reorder persists the drag-and-drop order.
        resources :video_tags, only: [ :index, :create, :update, :destroy ] do
          collection { patch :reorder }
        end
      end

      resources :videos, only: [ :index, :create, :show, :update, :destroy ]

      resources :players, only: %i[index show create update destroy] do
        member do
          post :merge
          post :calculate_skill_level
          get :skill_level_sources
          patch :set_primary
        end
      end
      resources :coaches, only: %i[index show create update destroy] do
        member do
          post :merge
          patch :set_primary
        end
      end
      resources :locations, only: %i[index show create update destroy] do
        # Public read-only discovery of curated playing venues (IDENTITY-286).
        # Collection route so it is not swallowed by `show`'s :id segment.
        collection do
          get :nearby
        end
        member do
          post :verify
          post :reject
          post :archive
          post :activate
        end
        resources :courts, only: %i[index create update destroy]
      end

      # Account-owned personal location assignments (Origin, Base, Current)
      resources :account_locations, path: "account/locations", only: %i[index create update destroy]

      resources :tournaments, only: [ :index, :show, :create, :update, :destroy ] do
        member do
          patch :archive
          patch :publish
          post :cancel
          post :restore
          post :participate
          delete :participate, to: "tournaments#destroy_participation"
          post :follow
          delete :follow, to: "tournaments#unfollow"
        end
        collection do
          get :options
        end
        resources :divisions, only: [ :create, :update, :destroy ], controller: :tournament_divisions
        resources :watch_links, only: [ :create, :update, :destroy ], controller: :tournament_watch_links
      end
      # A read-only account page for the profile catalogues. Editing continues
      # to use the existing singleton `/account` endpoint.
      resources :accounts, only: :show do
        collection do
          get :search
          # Member discovery search (Phase 2) - safe public member search
          # Get /api/v1/accounts/member_search?q=...
          get :member_search
          # Friends-of-friends recommendations (Phase 2)
          # Get /api/v1/accounts/suggestions
          get :suggestions
        end
      end
      resources :player_claims, only: %i[index show create] do
        collection do
          get :candidates
        end
        member do
          post :approve
          post :reject
          post :cancel
        end
      end
      # Unified claim workflow for player and coach profiles.
      resources :claim_invitations, only: %i[index show create] do
        collection do
          post :redeem
          get :received
          get :claimables
        end
        member do
          post :revoke
          post :accept
          post :decline
        end
      end


      # Who coaches whom: the ongoing coaching relationship between a coach and a
      # player. Deliberately separate from assessments — a coach needs no row here
      # to assess a player, and ending a relationship retracts nothing.
      #
      # No `destroy`: an ended relationship is the context that makes a past
      # assessment explicable, so it is retired with `end_date` instead. `end` is a
      # Ruby keyword, hence `end_relationship` (as `end_member` in organisations).
      resources :player_coaches, only: %i[index show create update] do
        member do
          post :end_relationship
        end
      end
      # A coach's assessment of a player. There is deliberately no `destroy`:
      # a rating is retracted with `PATCH status: "withdrawn"`, never deleted,
      # so `DELETE /api/v1/assessments/:id` is a 404 (phase 4, D18).
      resources :assessments, only: %i[index show create update]

      # Reusable weighted configurations (phase 5): authored once, applied to
      # many players. Deliberately no `destroy` — a definition is `archived`
      # once results quote it, never deleted (ASSESSMENT_DEFINITIONS_PLAN.md).
      # A member route, not a collection: the ids being reordered always belong
      # to one definition, so the definition is part of the URL and `set_definition`
      # (which `reorder` shares with show/update) can resolve it.
      resources :assessment_definitions, only: %i[index show create update destroy] do
        member do
          patch :reorder
          # Retirement is two-tier: archiving hides a configuration reversibly, and
          # is the ordinary action; destroy removes an unused one outright and is
          # admin-only. Both are separate routes so the reversible one is never
          # mistaken for the irreversible one.
          post :archive
          post :restore
        end
      end

      # A hierarchical organisational context: an international federation down to
      # a club, in one self-referencing table.
      #
      # `destroy` exists but is deliberately narrow: admin only, and refused for
      # anything with children or members. An organisation is *archived* to be
      # retired; a hard delete is for a mistake — a club created twice, a
      # placeholder never used — and neither the tree below it nor the membership
      # history of a real club may be destroyed as a side effect of tidying up.
      # Public nearby-organisations catalogue: read-only, no authentication,
      # returns active organisations whose verified default_location is within
      # radius. Distinct from the authenticated management index above.
      get "organisations/nearby", to: "organisations#nearby"

      resources :organisations, only: %i[index show create update destroy] do
        resources :organisation_locations, path: :locations, only: %i[index create destroy]
        member do
          post :archive
          post :restore
          # Multipart: a file upload rather than JSON. Kept on its own route so
          # `update` keeps a single content-type contract.
          post :logo
          # The personal watchlist bookmark, mirroring tournaments#follow: any
          # signed-in account may follow an organisation, member or not. Two
          # verbs, one path — and the DELETE names its action, since `unfollow`
          # is not a RESTful default.
          post :follow
          delete :follow, to: "organisations#unfollow"
          # Membership as a sub-resource of the organisation it belongs to: the
          # account id is in the URL because one account may belong to many
          # organisations, so an account's memberships are never a single record.
          get :members
          # The organisation's coach members, for the training forms' cascading
          # coach pickers.
          get :coaches
          # `action:` is required, not decorative: `post :members` would otherwise
          # route to the same `members` action as the GET above and silently
          # answer every write with a 200 and a roster.
          post :members, action: :create_member
          get :member_candidates
          # Distinct `as:` names: two routes cannot share one helper name, and both
          # verbs address the same account.
          patch "memberships/:membership_id", action: :update_member, as: :update_membership
          # Self-service leave: counterpart to `join`, no admin authority required.
          # Must come before the catch-all `memberships/:membership_id` route below.
          delete "memberships/leave", action: :leave, as: :leave_membership
          # Creator-scoped profile management must also precede the generic ID route,
          # otherwise Rails treats the literal `profile` as a membership id.
          post "memberships/profile", action: :add_created_profile_membership
          delete "memberships/profile", action: :remove_created_profile_membership
          delete "memberships/:membership_id", action: :end_member, as: :end_membership
          patch "members/:account_id", action: :update_member, as: :update_member
          delete "members/:account_id", action: :end_member, as: :end_member
          # Self-service, so it is a separate route rather than another verb on
          # `members`: `post :members` writes somebody *else's* roster row and is
          # gated on `can_manage_members`, while `join` writes your own and must
          # not be.
          post :join
          # Reviewing a self-service request: the id is the pending membership
          # itself, because that row is what is being decided — approver and
          # requester act on the same record from opposite sides.
          post "memberships/:membership_id/approve", action: :approve_member, as: :approve_membership
          post "memberships/:membership_id/reject", action: :reject_member, as: :reject_membership
        end

        # Weekly Playing Availability Timetables owned by this organisation
        # (IDENTITY-293). Any active member may create one; all active members
        # may respond. Member actions live on the standalone playing_schedules
        # resource below.
        resources :playing_schedules, only: %i[index create],
                  controller: "organisation_playing_schedules"
      end

      # Slug-based lookup (authenticated, uses public_slug instead of id)
      # Must come BEFORE resources :assessment_sessions to avoid :id conflict
      get "assessment_sessions/:public_slug", to: "assessment_sessions#show_by_slug", as: :assessment_session_by_slug

      # Share-token lookup (UNAUTHENTICATED, uses raw share token)
      # Must be placed before the resources :assessment_sessions to avoid conflicts with :id
      get "assessment_sessions/share/:share_token", to: "assessment_sessions#show_by_share_token", as: :assessment_session_by_share_token

      # `destroy` is scoped to drafts only (a published session is archival, and
      # the controller refuses it with 422 rather than offering a silent delete).
      resources :assessment_sessions, only: %i[index show create update destroy] do
        member do
          post :add_players
          patch :remove_players
          put :scores
          post :publish
          # A withdrawal retracts a published session and is reversible only by an
          # admin, so `restore` is the single route out of the withdrawn state and
          # `publish` deliberately is not.
          post :withdraw
          post :restore
          get :ranking
          post :regenerate_share_link
        end
      end

      # A consolidation is assembled as a draft (its sources may still be being
      # scored) and frozen by `publish`, which requires every source session to be
      # published. A published one is archival, so `destroy` is admin-only; the
      # ordinary retraction is `withdraw`, which is reversible.
      resources :ranking_consolidations, only: %i[index show create update destroy] do
        member do
          post :publish
          post :withdraw
          post :restore
          # The one supervised exception to a published ranking's immutability:
          # rebuild it so a source withdrawn *after* publication stops counting.
          post :recalculate
        end
      end

      # Coach-authored rubrics outside the club catalogue. `PATCH` only: an
      # in-use custom category may not be deleted, and configuration rows are
      # not offered a delete route at all.
      resources :discipline_customs, only: %i[index show create update]

      # Named rosters (squads/groups) used as reusable participant selections
      # for sessions. Archive-on-delete if used in sessions.
      resources :groups, except: %i[new edit] do
        member do
          post :members, to: "groups#add_members"
          # The roster is keyed on Account membership.
          delete "members/:account_id", to: "groups#remove_member"
          # Update member role (owner/coach/member)
          patch "memberships/:membership_id", action: :update_member, as: :update_membership
          # Self-service leave: counterpart to `join`, with no owner authority
          # required. This must precede the membership-id route below.
          delete "memberships/leave", action: :leave, as: :leave_membership
          get "member_candidates", action: :member_candidates
          # Literal profile routes must precede the generic membership-id route.
          post "memberships/profile", action: :add_created_profile_membership
          delete "memberships/profile", action: :remove_created_profile_membership
          # Remove member by membership_id
          delete "memberships/:membership_id", action: :end_member, as: :end_membership
          # Self-service join, mirroring organisations: `add_members` writes
          # somebody *else's* row and is owner-gated, while `join` writes your own.
          post :join
          # Reviewing a pending join request — the same split as organisations:
          # an approver decides, the requester may withdraw.
          post "memberships/:membership_id/approve", action: :approve_member, as: :approve_membership
          post "memberships/:membership_id/reject", action: :reject_member, as: :reject_membership
        end

        # Group announcements (IDENTITY-291): owner-published, read by members,
        # no replies. Publishing authorization lives in the API, not the UI.
        resources :announcements, only: %i[index create], controller: "group_announcements"

        # Weekly Playing Availability Timetables owned by this group
        # (IDENTITY-293). Any active member may create one; all active members
        # may respond. Member actions live on the standalone playing_schedules
        # resource below.
        resources :playing_schedules, only: %i[index create],
                  controller: "group_playing_schedules"
      end

      # Owner/author actions on a single announcement (nested list/publish above).
      resources :group_announcements, only: %i[update destroy]

      # Member actions on a single Playing Schedule (IDENTITY-293): the weekly
      # grid read, metadata/cap edits, lifecycle, and the caller's own
      # availability write (put) and withdrawal (delete). Ownership is resolved
      # from the record itself — a group-owned schedule and an
      # organisation-owned schedule are reachable through the same paths and
      # never through each other's owner's nested paths.
      resources :playing_schedules, only: %i[show update] do
        member do
          post :close
          post :reopen
          put :availability, action: :set_availability
          delete :availability, action: :withdraw_availability
        end
      end

      # Private one-to-one messaging (IDENTITY-291). Read access is scoped to the
      # caller's participation inside the controllers; `mark_read` records the
      # per-participant read position that drives unread counts.
      resources :conversations, only: %i[index create show] do
        collection do
          # One COUNT for the navigation badge across all conversations.
          get :unread_total
          # Find conversation by the other participant's slug
          get :by_slug, path: "by_slug/:slug", action: "show_by_slug"
        end
        member do
          patch :mark_read
        end
        resources :messages, only: %i[index create], controller: "conversation_messages"
      end
      # Edit / soft-delete a single message (sender-only; see MessagesController).
      resources :messages, only: %i[update destroy]

      resources :training_sessions

      resources :analyses, only: %i[index show create update destroy] do
        member do
          post :publish
          post :archive
          post :link_assessment_session
          delete "assessment_sessions/:assessment_session_id", action: :unlink_assessment_session, as: :assessment_session
        end
        resources :analysis_videos, path: :videos, only: %i[create destroy]
        resources :analysis_comments, path: :comments, only: %i[create destroy]
      end

      resources :analysis_requests, only: %i[index show create update destroy] do
        collection do
          get :guest_access, action: :guest_access, path: "guest_access/:token"
        end
        member do
          post :accept
          post :reject
          post :quote
          post :assign_coach
          post :mark_invoice_sent
          post :email_invoice
          post :mark_paid
          post :start_work
          post :start_analysis
          post :complete
          post :cancel
          post :internal_notes, action: :add_internal_note
        end
        member do
          post :link_assessment_session
          delete "assessment_sessions/:assessment_session_id", action: :unlink_assessment_session, as: :assessment_session
        end
        resources :analysis_request_videos, path: :videos, only: %i[create destroy]
        resources :analysis_request_messages, path: :messages, only: %i[create index]
        resources :analysis_request_documents, path: :deliverables, only: %i[create index] do
          member do
            get :download, action: :download_deliverable
          end
        end
      end

      # Guest reply path: the token is the credential, so it cannot sit under
      # the authenticated resource above.
      post "analysis_requests/guest_access/:token/messages",
           to: "analysis_request_messages#guest_create",
           as: :guest_analysis_request_messages

      resources :analysis_packages, only: [:index, :show, :create, :update, :destroy] do
        collection do
          get :admin_index
        end
      end

      resources :analysis_request_claims, only: [:new, :create], path: "analysis-requests/claim" do
        collection do
          get :new, action: :new, path: ":token"
        end
      end

      namespace :coach do
        resources :analysis_requests, only: [:index, :show] do
          member do
            post :start_work
            post :complete
            post :annotations, action: :add_annotation
            post :deliverables, action: :upload_deliverable
          end
        end
      end

      resources :analysis_videos, only: [] do
        resources :analysis_annotations, path: :annotations, only: %i[create update destroy]
      end

      # Recurring training (IDENTITY-184). Templates are archived rather than
      # deleted, so no destroy route is exposed. Series generation happens on
      # create; bulk operations are added as later phases land.
      resources :training_templates, only: %i[index show create update] do
        member do
          post :archive
          post :restore
          post :clone
        end
      end

      resources :training_series, only: %i[index show create] do
        collection do
          post :preview
        end
        member do
          get :sessions
          post :bulk_cancel
          post :bulk_delete
          post :stop
          post :cancel_future
          post :update_future
          post :split
        end
      end

      # Admin role management
      namespace :admin do
        resources :users, only: [ :index, :show, :destroy, :create ] do
          post "roles", to: "users#add_role", as: :add_role
          delete "roles/:role", to: "users#remove_role", as: :remove_role
          post "send_invitation", to: "users#send_invitation", as: :send_invitation
        end

        # Admin account invitations
        resource :account, only: [] do
          post "invitation", to: "accounts/invitations#create"
        end

        # Admin Settings CRUD (JSON for the React SPA)
        resources :skills, only: [ :index, :show, :create, :update, :destroy ]
        resources :disciplines, only: [ :index, :show, :create, :update, :destroy ]
        resources :drills, only: [ :index, :show, :create, :update, :destroy ]

        # Admin audit logs (read-only)
        resources :logs, only: [ :index, :show ]

        # Internal contact-message inbox (IDENTITY-259). Authorised by
        # ContactMessagePolicy — the platform-wide `admin` and `curator` roles,
        # not the admin-area gate, because Curators manage support enquiries.
        resources :contact_messages, only: [ :index, :show, :update ] do
          collection do
            get :unread_count
          end
        end

        # Admin "Act as User" impersonation
        resource :impersonations, only: %i[create destroy], controller: "impersonations"

        # Global configuration (admin only): singleton settings for the
        # Configuration page — log persistence toggle, test-mode email
        # notifications.
        resource :configuration, controller: "configurations", only: [ :show, :update ]

        # Generic app_settings rows (key/value) for the Configuration page's
        # custom-settings table. Uses the setting key as the identifier.
        resources :app_settings, param: :key, only: [ :index, :create, :update, :destroy ]

        # Admin Analysis Requests (IDENTITY-265)
        resources :analysis_requests, only: [ :index, :show ] do
          member do
            post :accept
            post :reject
            post :quote
            post :assign_coach
            post :internal_notes, action: :add_internal_note
          end
        end

        # Invoice ledger (IDENTITY-265). Sending the PDF invoice is the only
        # write: issuing/paying stays on the request workflow above.
        resources :analysis_request_invoices, path: "invoices", only: [ :index, :show ] do
          member do
            post :email
          end
        end

        # Tail of the application's Rails log file
        resources :system_logs, only: [ :index ], defaults: { format: :json }

        # Subscription and Stripe billing administration (IDENTITY-116).
        # Plan/feature CRUD is non-destructive for anything with history, and
        # manual assignments require an audit reason.
        resources :subscriptions, only: [ :index, :show, :create, :update, :destroy ] do
          member { put :features }
        end
        resources :subscription_features, only: [ :index, :create, :update, :destroy ]
        post "billing/assignments", to: "billing_assignments#create"
        get "billing/subscriptions", to: "billing_records#index"
        get "billing/events", to: "billing_records#events"
        get "billing/diagnostics", to: "billing_records#diagnostics"
      end

      resource :account, only: %i[show update], controller: "accounts"
      patch "account/password", to: "accounts#update_password"

      # Public profile endpoint - accessible to anonymous visitors when the
      # AccountProfile visibility is set to public.
      get "/profiles/:slug", to: "public_profiles#show", as: :public_profile
      get "/profiles/:slug/dashboard", to: "public_profiles#dashboard"
      get "/profiles/:slug/player", to: "public_profiles#player"
      get "/profiles/:slug/coach", to: "public_profiles#coach"
      get "/profiles/:slug/photos", to: "public_profiles#photos"
      get "/profiles/:slug/videos", to: "public_profiles#videos"
      get "/profiles/:slug/about", to: "public_profiles#about"
      get "/profiles/:slug/avatar", to: "public_profiles#avatar_image"
      get "/profiles/:slug/cover_image", to: "public_profiles#cover_image_file"
      get "/profiles/:slug/photos/:photo_id/image", to: "public_profiles#photo_image"

      # Owner endpoint - requires authentication
      namespace :me do
        resource :public_profile, controller: "public_profiles", only: %i[show update] do
          get :preview
          post :avatar
          delete :avatar, action: :destroy_avatar
          post :cover_image
          delete :cover_image, action: :destroy_cover_image
          resources :history_entries, only: %i[index create update destroy], controller: :profile_history_entries
          resources :photos, only: %i[index create update destroy], controller: :profile_photos do
            collection { patch :reorder }
          end
          resources :videos, only: %i[index create update destroy], controller: :profile_videos
        end
      end
  # Friendships (IDENTITY-277)
  resources :friendships, only: %i[create index destroy] do
    member do
      post :accept
      post :decline
      post :cancel
    end
  end
  get "friendship_requests/received", to: "friendship_requests#received"
  get "friendship_requests/sent", to: "friendship_requests#sent"
  get "friendship_requests/count", to: "friendship_requests#count"

  # Account follows (IDENTITY-277)
  resources :account_follows, path: "account/follows", only: %i[create destroy] do
    collection do
      get :followers
      get :following
    end
    member do
      post :silence
      post :unsilence
    end
  end

  # Account blocks (IDENTITY-277)
  resources :account_blocks, path: "account/blocks", only: %i[create index destroy]

  # Viewer relationship state (IDENTITY-277)
  get "accounts/:account_id/relationship", to: "relationships#show"
end
end

# Crawler/social-share HTML for public profiles. The SPA remains at /profiles/:slug.
get "public_profiles/:slug", to: "public/profiles#show", as: :public_profile_page

# Public weather share page (no auth, serves HTML with OG metadata)
# This route must be accessible at the frontend domain for WhatsApp previews
get "weather/:public_token", to: "public/weather_shares#show", as: :public_weather_share
end


