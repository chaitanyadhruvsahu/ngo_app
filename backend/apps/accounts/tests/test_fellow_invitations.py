from urllib.parse import parse_qs, urlsplit

from django.core import mail
from django.test import override_settings
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.accounts.models import FellowInvitation, FellowProfile, User


@override_settings(EMAIL_AUTH_ENABLED=False)
class FellowInvitationTests(APITestCase):
    issue = "/api/v1/admin/fellows/invite"
    accept = "/api/v1/auth/invitations/accept"
    address = "fellow@example.org"

    def setUp(self):
        self.admin = User.objects.create_superuser(email="admin@example.org", password="test-admin-pwd")

    def invite(self):
        self.client.force_authenticate(self.admin)
        response = self.client.post(self.issue, {"email": self.address.upper()})
        self.assertEqual(response.status_code, 201)
        self.assertIn("no-store", response["Cache-Control"])
        link = urlsplit(response.data["invite_url"])
        self.assertEqual(link.query, "")
        path, query = link.fragment.split("?")
        self.assertEqual(path, "/join")
        self.client.force_authenticate(None)
        return parse_qs(query)["token"][0]

    def join(self, token, password="valid-test-passphrase"):
        return self.client.post(self.accept, {"token": token, "new_password": password, "role": "admin"})

    def test_invitation_activation_without_mail(self):
        token = self.invite()
        self.assertNotEqual(FellowInvitation.objects.get().token_hash, token)
        self.assertFalse(User.objects.filter(email=self.address).exists())
        self.assertEqual(self.join(token, "short").status_code, 400)
        self.assertEqual(self.join(token).status_code, 201)
        user = User.objects.get(email=self.address)
        self.assertEqual(user.status, User.Status.ACTIVE)
        self.assertEqual(user.role, User.Role.FELLOW)
        self.assertFalse(user.is_staff or user.is_superuser)
        self.assertEqual(user.fellow_profile.onboarding_step, FellowProfile.OnboardingStep.PROFILE_PENDING)
        self.assertEqual(self.join(token).status_code, 400)
        self.assertEqual(self.client.post("/api/v1/auth/login", {
            "email": self.address, "password": "valid-test-passphrase",
        }).status_code, 200)
        self.assertEqual(len(mail.outbox), 0)

    def test_replaced_and_expired_links(self):
        old = self.invite()
        new = self.invite()
        self.assertEqual(self.join(old).status_code, 400)
        FellowInvitation.objects.update(expires_at=timezone.now())
        self.assertEqual(self.join(new).status_code, 400)
        self.assertFalse(User.objects.filter(email=self.address).exists())

    def test_cannot_change_existing_account_or_issue_as_fellow(self):
        token = self.invite()
        user = User.objects.create_user(email=self.address, password="original-password", status="disabled")
        self.assertEqual(self.join(token).status_code, 409)
        self.client.force_authenticate(self.admin)
        self.assertEqual(self.client.post(self.issue, {"email": self.address}).status_code, 409)
        self.client.force_authenticate(None)
        self.assertEqual(self.client.post(self.issue, {"email": self.address}).status_code, 401)
        self.client.force_authenticate(user)
        self.assertEqual(self.client.post(self.issue, {"email": self.address}).status_code, 403)
        user.refresh_from_db()
        self.assertTrue(user.check_password("original-password"))
        self.assertEqual(user.status, "disabled")
