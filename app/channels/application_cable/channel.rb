module ApplicationCable
  # Base class for channels. Subscription authorization lives in each channel;
  # identity comes from Connection#current_user.
  class Channel < ActionCable::Channel::Base
  end
end
