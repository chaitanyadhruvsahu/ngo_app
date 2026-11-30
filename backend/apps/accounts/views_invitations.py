import secrets
from datetime import timedelta
from urllib.parse import urlencode

from django.conf import settings
from django.db import IntegrityError, transaction
from django.utils import timezone
from rest_framework import serializers
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.accounts.models import FellowInvitation, FellowProfile, User
from apps.accounts.permissions import IsAdmin
from apps.accounts.serializers import PasswordResetConfirmSerializer
from apps.accounts.services.audit import log_auth_event
from apps.accounts.services.tokens import hash_token
from apps.core.exceptions import error_response


class InviteEmailSerializer(serializers.Serializer):
    email = serializers.EmailField(max_length=254)


class FellowInviteView(APIView):
    permission_classes = [IsAdmin]

    def post(self, request):
        serializer = InviteEmailSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data["email"].lower()
        if User.objects.filter(email=email).exists():
            return error_response("account_exists", "This email already has an account.", 409)

        token = secrets.token_urlsafe(32)
        expiry = timezone.now() + timedelta(hours=48)
        invitation, _ = FellowInvitation.objects.update_or_create(
            email=email, defaults={"token_hash": hash_token(token), "expires_at": expiry}
        )
        link = f"{settings.FRONTEND_BASE_URL.rstrip('/')}/#/join?{urlencode({'token': token})}"
        log_auth_event("fellow_invite_created", user_id=str(request.user.id), invitation_id=invitation.pk)
        response = Response({"invite_url": link, "email": email, "expires_at": expiry}, status=201)
        response["Cache-Control"] = "private, no-store"
        return response


class AcceptFellowInviteView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_scope = "auth-verify"

    @transaction.atomic
    def post(self, request):
        serializer = PasswordResetConfirmSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        invitation = FellowInvitation.objects.select_for_update().filter(
            token_hash=hash_token(serializer.validated_data["token"]), expires_at__gt=timezone.now()
        ).first()
        if invitation is None:
            return error_response("invalid_invite", "Ask your administrator for a new invitation.", 400)

        # A registration or a staff-created account may have claimed the address
        # since the invite was issued. An invite can only create a new account.
        try:
            with transaction.atomic():
                user = User.objects.create_user(
                    email=invitation.email, password=serializer.validated_data["new_password"],
                    role=User.Role.FELLOW, status=User.Status.ACTIVE,
                )
        except IntegrityError:
            if not User.objects.filter(email=invitation.email).exists():
                raise
            invitation.delete()
            return error_response("account_exists", "This email already has an account.", 409)

        FellowProfile.objects.create(user=user, onboarding_step=FellowProfile.OnboardingStep.PROFILE_PENDING)
        log_auth_event("fellow_invite_accepted", user_id=str(user.id), invitation_id=invitation.pk)
        invitation.delete()
        response = Response({"email": user.email}, status=201)
        response["Cache-Control"] = "private, no-store"
        return response
