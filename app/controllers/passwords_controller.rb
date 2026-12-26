class PasswordsController < ApplicationController
  allow_unauthenticated_access
  before_action :set_user_by_token, only: %i[ edit update ]

  def new
  end

  def create
    if user = User.find_by(email_address: params[:email_address])
      PasswordsMailer.reset(user).deliver_later
    end

    redirect_to new_session_path, notice: "If an account matches that email address, you’ll receive password reset instructions."
  end

  def edit
  end

  def update
    attributes = params.permit(:password, :password_confirmation)
    password = attributes[:password]

    if !password.is_a?(String) || password.empty?
      @user.errors.add(:password, :blank)
    elsif @user.update(attributes)
      redirect_to new_session_path, notice: "Password has been reset."
      return
    end

    flash.now[:alert] = "Check the password fields and try again."
    render :edit, status: :unprocessable_entity
  end

  private
    def set_user_by_token
      @user = User.find_by_password_reset_token(params[:token])
      redirect_to new_password_path, alert: "Password reset link is invalid or has expired." unless @user
    end
end
