import {test, after} from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {initializeApp, deleteApp} from 'firebase/app';
import {getAuth, connectAuthEmulator, createUserWithEmailAndPassword, signInWithEmailAndPassword, signOut, sendEmailVerification, applyActionCode, reload, getIdTokenResult, sendPasswordResetEmail, verifyPasswordResetCode, confirmPasswordReset} from 'firebase/auth';

// Never use the production project or deliver real mail in this suite.
const host = process.env.FIREBASE_AUTH_EMULATOR_HOST;
if (!host || !/^127\.0\.0\.1:\d+$/.test(host)) throw new Error('Run against the local demo-findit Auth Emulator');
const app = initializeApp({projectId: 'demo-findit', apiKey: 'demo-key'}, 'password-link-tests');
const auth = getAuth(app);
connectAuthEmulator(auth, `http://${host}`, {disableWarnings: true});
after(() => deleteApp(app));

test('동일 이메일의 비밀번호 중복 가입은 거절되고 기존 계정으로 로그인된다', async () => {
  const email = `dedup-${randomUUID()}@example.com`;
  const first = await createUserWithEmailAndPassword(auth, email, 'password1');
  const uid = first.user.uid;
  assert.equal(first.user.emailVerified, false);
  await assert.rejects(createUserWithEmailAndPassword(auth, email, 'anotherPassword1'), e => e.code === 'auth/email-already-in-use');
  assert.equal(auth.currentUser.uid, uid);
  await signOut(auth);
  const login = await signInWithEmailAndPassword(auth, email, 'password1');
  assert.equal(login.user.uid, uid);
  assert.equal(login.user.emailVerified, false);
});

test('Firebase 기본 인증 링크 적용 후 reload·토큰 갱신에 인증 상태가 반영된다', async () => {
  const email = `verify-${randomUUID()}@example.com`;
  const {user} = await createUserWithEmailAndPassword(auth, email, 'password1');
  await sendEmailVerification(user);
  const response = await fetch(`http://${host}/emulator/v1/projects/demo-findit/oobCodes`);
  assert.equal(response.ok, true);
  const {oobCodes} = await response.json();
  const verification = oobCodes.find(c => c.email === email && c.requestType === 'VERIFY_EMAIL');
  assert.ok(verification?.oobCode);
  assert.equal((await getIdTokenResult(user, true)).claims.email_verified, false);
  await assert.rejects(applyActionCode(auth, 'invalid-verification-link'), e => e.code === 'auth/invalid-action-code');
  await reload(user);
  assert.equal(user.emailVerified, false);
  await applyActionCode(auth, verification.oobCode);
  await reload(user);
  assert.equal(user.emailVerified, true);
  assert.equal((await getIdTokenResult(user, true)).claims.email_verified, true);
});

test('재설정 링크 적용 후 기존 비밀번호는 거절되고 같은 계정으로 새 비밀번호 로그인된다', async () => {
  const email = `reset-${randomUUID()}@example.com`;
  const {user} = await createUserWithEmailAndPassword(auth, email, 'oldPassword1');
  const uid = user.uid;
  await signOut(auth);
  await sendPasswordResetEmail(auth, email);
  assert.equal(auth.currentUser, null);
  const response = await fetch(`http://${host}/emulator/v1/projects/demo-findit/oobCodes`);
  assert.equal(response.ok, true);
  const {oobCodes} = await response.json();
  const reset = oobCodes.find(c => c.email === email && c.requestType === 'PASSWORD_RESET');
  assert.ok(reset?.oobCode);
  assert.equal(await verifyPasswordResetCode(auth, reset.oobCode), email);
  await assert.rejects(confirmPasswordReset(auth, 'invalid-reset-link', 'newPassword1'));
  await confirmPasswordReset(auth, reset.oobCode, 'newPassword1');
  await assert.rejects(confirmPasswordReset(auth, reset.oobCode, 'anotherPassword1'));
  await assert.rejects(signInWithEmailAndPassword(auth, email, 'oldPassword1'));
  const login = await signInWithEmailAndPassword(auth, email, 'newPassword1');
  assert.equal(login.user.uid, uid);
  // Possession of a valid reset link also proves mailbox ownership in Firebase.
  assert.equal(login.user.emailVerified, true);
});
