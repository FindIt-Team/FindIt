import { before, after, beforeEach, test } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, collection, getDoc, getDocs, setDoc, updateDoc, deleteDoc, Timestamp, serverTimestamp, setLogLevel } from 'firebase/firestore';

setLogLevel('silent');
let env;
before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-findit',
    firestore: {
      host: '127.0.0.1', port: 18180,
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
    },
  });
});
after(async () => { await env?.cleanup(); });
beforeEach(async () => { await env.clearFirestore(); });

const db = (uid = 'a', verified = true) => env.authenticatedContext(uid, { email_verified: verified }).firestore();
const profile = async (database, uid = 'a') =>
  setDoc(doc(database, 'users', uid), { nickname: '학생', createdAt: serverTimestamp() });
const item = (overrides = {}) => ({
  authorId: 'a', authorNickname: '학생', type: 'LOST', category: 'OTHER',
  title: '검은 지갑', description: '테스트용 물품 특징', location: '테스트 장소',
  occurredAt: Timestamp.fromMillis(1577836800000),
  handoffInfo: '테스트 공용 채널에서 확인해 주세요.',
  status: 'OPEN', createdAt: serverTimestamp(), updatedAt: serverTimestamp(), ...overrides,
});
const create = async () => {
  const owner = db(); await profile(owner);
  await setDoc(doc(owner, 'items', 'one'), item());
  return owner;
};

test('미인증 가입자는 본인 프로필만 생성·조회하고 가입 시각은 변경할 수 없다', async () => {
  const owner = db('a', false);
  await assertSucceeds(profile(owner));
  await assertSucceeds(getDoc(doc(owner, 'users', 'a')));
  await assertSucceeds(updateDoc(doc(owner, 'users', 'a'), { nickname: '새이름' }));
  await assertFails(updateDoc(doc(owner, 'users', 'a'), { createdAt: Timestamp.now() }));
  await assertFails(setDoc(doc(owner, 'users', 'b'), { nickname: '학생', createdAt: serverTimestamp() }));
  await assertFails(getDocs(collection(owner, 'users')));
  await assertFails(getDoc(doc(db('b'), 'users', 'a')));
  await assertFails(updateDoc(doc(owner, 'users', 'a'), { email: 'private@example.com' }));
});

test('프로필은 빈 닉네임·길이 초과·비밀번호·임의 가입 시각을 거절한다', async () => {
  for (const nickname of ['', ' ', 'a', ' a', 'a ', 'a'.repeat(11)]) {
    await assertFails(setDoc(doc(db(), 'users', 'a'), { nickname, createdAt: serverTimestamp() }));
  }
  await assertFails(setDoc(doc(db(), 'users', 'a'), { nickname: '학생', createdAt: Timestamp.fromMillis(0) }));
  await assertFails(setDoc(doc(db(), 'users', 'a'), { nickname: '학생', createdAt: serverTimestamp(), password: 'secret' }));
});

test('미로그인·미인증 사용자는 게시글을 조회하거나 생성할 수 없다', async () => {
  await create();
  const anonymous = env.unauthenticatedContext().firestore();
  for (const database of [anonymous, db('b', false)]) {
    await assertFails(getDoc(doc(database, 'items', 'one')));
    await assertFails(getDocs(collection(database, 'items')));
    await assertFails(setDoc(doc(database, 'items', 'two'), item({ authorId: 'b' })));
  }
});

test('인증된 사용자의 LOST·FOUND 등록과 다른 계정의 조회를 허용한다', async () => {
  const owner = await create();
  await assertSucceeds(setDoc(doc(owner, 'items', 'two'), item({ type: 'FOUND', category: 'ELECTRONICS', description: '1층에서\n발견했어요.' })));
  await assertSucceeds(getDoc(doc(db('b'), 'items', 'one')));
  await assertSucceeds(getDocs(collection(db('b'), 'items')));
});

test('타인 작성자·닉네임 위조와 비정상 필드·Enum·길이·미래 날짜를 거절한다', async () => {
  const owner = db(); await profile(owner);
  const bad = [
    { authorId: 'b' }, { authorNickname: '위조' }, { category: 'UNKNOWN' },
    { type: 'UNKNOWN' }, { status: 'COMPLETED' }, { title: ' ' },
    { title: 'a'.repeat(51) }, { description: 'a'.repeat(501) },
    { location: 'a'.repeat(81) }, { handoffInfo: '' }, { handoffInfo: 'a'.repeat(301) },
    { occurredAt: Timestamp.fromMillis(Date.now() + 86400000) },
    { createdAt: Timestamp.fromMillis(0) }, { updatedAt: Timestamp.fromMillis(0) },
    { admin: true },
  ];
  for (const value of bad) {
    await assertFails(setDoc(doc(owner, 'items', 'bad'), item(value)));
  }
});

test('타인 수정·삭제·완료와 작성자의 authorId·createdAt 변조를 거절한다', async () => {
  const owner = await create();
  const other = doc(db('b'), 'items', 'one');
  await assertFails(updateDoc(other, { title: '변조', updatedAt: serverTimestamp() }));
  await assertFails(updateDoc(other, { status: 'COMPLETED', updatedAt: serverTimestamp() }));
  await assertFails(deleteDoc(other));
  const ref = doc(owner, 'items', 'one');
  await assertFails(updateDoc(ref, { authorId: 'b', updatedAt: serverTimestamp() }));
  await assertFails(updateDoc(ref, { createdAt: Timestamp.fromMillis(0), updatedAt: serverTimestamp() }));
  await assertFails(updateDoc(ref, { authorNickname: '변조', updatedAt: serverTimestamp() }));
});

test('작성자는 OPEN 글 수정·완료가 가능하고 완료 글 수정·재개방은 거절한다', async () => {
  const owner = await create();
  const ref = doc(owner, 'items', 'one');
  await assertSucceeds(updateDoc(ref, { title: '수정된 지갑', updatedAt: serverTimestamp() }));
  await assertFails(updateDoc(ref, { title: '완료시 변조', status: 'COMPLETED', updatedAt: serverTimestamp() }));
  await assertSucceeds(updateDoc(ref, { status: 'COMPLETED', updatedAt: serverTimestamp() }));
  await assertFails(updateDoc(ref, { title: '완료 후 수정', updatedAt: serverTimestamp() }));
  await assertFails(updateDoc(ref, { status: 'OPEN', updatedAt: serverTimestamp() }));
  await assertSucceeds(deleteDoc(ref));
});

test('미인증 작성자도 본인 글 수정·삭제·완료와 인증 플래그 위조가 거절된다', async () => {
  await create();
  const unverified = db('a', false);
  const ref = doc(unverified, 'items', 'one');
  await assertFails(updateDoc(ref, {title: '인증 우회', updatedAt: serverTimestamp()}));
  await assertFails(updateDoc(ref, {status: 'COMPLETED', updatedAt: serverTimestamp()}));
  await assertFails(deleteDoc(ref));
  await assertFails(updateDoc(doc(unverified, 'users', 'a'), {email_verified: true}));
  await assertFails(updateDoc(doc(unverified, 'users', 'a'), {emailVerified: true}));
});

test('사진 경로는 본인·현재 게시글의 JPG/PNG만 허용하며 제거와 기존 글 수정을 지원한다', async () => {
  const owner = await create();
  const ref = doc(owner, 'items', 'one');
  const valid = `a/one/${'a'.repeat(64)}.jpg`;
  await assertSucceeds(updateDoc(ref, { imagePath: valid, updatedAt: serverTimestamp() }));
  await assertSucceeds(getDoc(doc(db('b'), 'items', 'one')));
  for (const imagePath of [true, '', `b/one/${'a'.repeat(64)}.jpg`, `a/two/${'a'.repeat(64)}.jpg`, `a/one/${'a'.repeat(64)}.svg`, 'https://example.com/a.jpg', `a/one/${'a'.repeat(64)}Xjpg`]) {
    await assertFails(updateDoc(ref, { imagePath, updatedAt: serverTimestamp() }));
  }
  await assertFails(updateDoc(doc(db('b'), 'items', 'one'), {imagePath: null, updatedAt: serverTimestamp()}));
  await assertSucceeds(updateDoc(ref, {imagePath: null, updatedAt: serverTimestamp()}));
  await assertSucceeds(updateDoc(ref, { title: '사진 제거 후 수정', updatedAt: serverTimestamp() }));
});
