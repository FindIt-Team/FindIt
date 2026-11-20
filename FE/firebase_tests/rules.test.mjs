import { before, after, beforeEach, test } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, collection, getDoc, getDocs, setDoc, updateDoc, deleteDoc, query, where, orderBy, writeBatch, Timestamp, serverTimestamp, setLogLevel } from 'firebase/firestore';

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

const firstMessageId = 'a'.repeat(20);
const replyId = 'b'.repeat(20);
const roomRef = (database, id = 'one:b') => doc(database, 'chatRooms', id);
const messageRef = (database, messageId = firstMessageId, id = 'one:b') =>
  doc(roomRef(database, id), 'messages', messageId);

function sendChat(database, {
  createRoom = false, id = 'one:b', messageId = firstMessageId, senderId = 'b',
  body = '안녕하세요. 지갑 안쪽 색상을 확인할 수 있을까요?', roomOverrides = {}, replyToId,
} = {}) {
  const batch = writeBatch(database);
  const summary = { lastMessageId: messageId, lastMessage: body, updatedAt: serverTimestamp() };
  if (createRoom) {
    batch.set(roomRef(database, id), {
      itemId: 'one', itemTitle: '검은 지갑', authorId: 'a', authorNickname: '학생',
      requesterId: 'b', requesterNickname: '학생', participantIds: ['a', 'b'],
      createdAt: serverTimestamp(), ...summary, ...roomOverrides,
    });
  } else {
    batch.update(roomRef(database, id), { ...summary, ...roomOverrides });
  }
  batch.set(messageRef(database, messageId, id), {
    senderId, text: body, createdAt: serverTimestamp(),
    ...(replyToId === undefined ? {} : { replyToId }),
  });
  return batch.commit();
}

test('문의자와 게시글 작성자는 같은 대화방에서 메시지를 읽고 답장할 수 있다', async () => {
  const owner = await create();
  const requester = db('b');
  await profile(requester, 'b');
  const absent = await assertSucceeds(getDoc(roomRef(requester)));
  if (absent.exists()) throw new Error('첫 메시지 전에는 대화방이 없어야 합니다.');

  await assertSucceeds(sendChat(requester, { createRoom: true }));
  await assertSucceeds(sendChat(owner, { messageId: replyId, senderId: 'a', body: '안쪽은 검정색이에요.' }));
  await assertSucceeds(getDoc(messageRef(requester, replyId)));
  await assertSucceeds(getDoc(messageRef(owner)));
  const rooms = await assertSucceeds(getDocs(query(
    collection(owner, 'chatRooms'), where('participantIds', 'array-contains', 'a'), orderBy('updatedAt', 'desc'),
  )));
  if (rooms.size !== 1 || rooms.docs[0].data().lastMessageId !== replyId) {
    throw new Error('대화 목록에 새 답장이 반영되어야 합니다.');
  }
});

test('제3자와 이메일 미인증 사용자의 대화 조회·목록·전송을 차단한다', async () => {
  await create();
  const requester = db('b');
  await profile(requester, 'b');
  await sendChat(requester, { createRoom: true });

  for (const outsider of [db('c'), db('a', false), env.unauthenticatedContext().firestore()]) {
    await assertFails(getDoc(roomRef(outsider)));
    await assertFails(getDocs(collection(roomRef(outsider), 'messages')));
    await assertFails(sendChat(outsider, { messageId: replyId, senderId: 'a' }));
  }
  await assertFails(getDocs(collection(requester, 'chatRooms')));
  await assertFails(getDocs(query(collection(db('c'), 'chatRooms'), where('participantIds', 'array-contains', 'b'))));
});

test('대화방 중복·작성자와 참가자 위조·완료 글 신규 문의를 차단한다', async () => {
  const owner = await create();
  const requester = db('b');
  await profile(requester, 'b');
  await assertFails(sendChat(requester, { createRoom: true, id: 'other:b' }));
  await assertFails(sendChat(requester, { createRoom: true, roomOverrides: { participantIds: ['a', 'b', 'c'] } }));
  await assertFails(sendChat(requester, { createRoom: true, roomOverrides: { authorId: 'c' } }));
  await assertFails(sendChat(owner, {
    createRoom: true, id: 'one:a', senderId: 'a',
    roomOverrides: { requesterId: 'a', participantIds: ['a', 'a'] },
  }));
  await assertSucceeds(sendChat(requester, { createRoom: true }));
  await assertFails(sendChat(requester, { createRoom: true, messageId: replyId }));
  await updateDoc(doc(owner, 'items', 'one'), { status: 'COMPLETED', updatedAt: serverTimestamp() });
  const other = db('c');
  await profile(other, 'c');
  await assertFails(sendChat(other, {
    createRoom: true, id: 'one:c', senderId: 'c',
    roomOverrides: { requesterId: 'c', participantIds: ['a', 'c'] },
  }));
  await assertSucceeds(sendChat(owner, { messageId: replyId, senderId: 'a' }));
});

test('발신자 위조, 메시지 단독 저장, 대화 요약 변조, 메시지 수정·삭제를 차단한다', async () => {
  await create();
  const requester = db('b');
  await profile(requester, 'b');
  await sendChat(requester, { createRoom: true });

  await assertFails(sendChat(requester, { messageId: replyId, senderId: 'a' }));
  await assertFails(sendChat(requester, { messageId: replyId, body: '   ' }));
  await assertFails(sendChat(requester, { messageId: replyId, body: 'a'.repeat(1001) }));
  await assertFails(sendChat(requester, { messageId: replyId, roomOverrides: { lastMessage: '다른 내용' } }));
  await assertFails(sendChat(requester, { messageId: replyId, roomOverrides: { participantIds: ['b', 'c'] } }));
  await assertFails(setDoc(messageRef(requester, replyId), { senderId: 'b', text: '메시지', createdAt: serverTimestamp() }));
  await assertFails(updateDoc(roomRef(requester), { lastMessage: '다른 내용', updatedAt: serverTimestamp() }));
  await assertFails(updateDoc(messageRef(requester), { text: '수정' }));
  await assertFails(deleteDoc(messageRef(requester)));
});

test('답장은 같은 대화방의 삭제되지 않은 상대 메시지만 참조한다', async () => {
  const owner = await create();
  const requester = db('b');
  await profile(requester, 'b');
  await sendChat(requester, { createRoom: true });

  await assertFails(sendChat(requester, { messageId: replyId, replyToId: firstMessageId }));
  await assertFails(sendChat(owner, { messageId: replyId, senderId: 'a', replyToId: 'c'.repeat(20) }));
  await assertFails(sendChat(owner, { messageId: replyId, senderId: 'a', replyToId: 'other/room' }));
  await assertSucceeds(sendChat(owner, { messageId: replyId, senderId: 'a', replyToId: firstMessageId }));

  const tombstone = { text: '삭제된 메시지입니다.', deletedAt: serverTimestamp() };
  await assertSucceeds(updateDoc(messageRef(requester), tombstone));
  await assertFails(sendChat(owner, { messageId: 'c'.repeat(20), senderId: 'a', replyToId: firstMessageId }));
  const reply = await assertSucceeds(getDoc(messageRef(requester, replyId)));
  if (reply.data().replyToId !== firstMessageId) throw new Error('답장 참조가 저장되어야 합니다.');
});

test('최신 메시지 삭제는 발신자만 대화 요약과 함께 처리할 수 있다', async () => {
  const owner = await create();
  const requester = db('b');
  await profile(requester, 'b');
  await sendChat(requester, { createRoom: true });
  const original = (await getDoc(roomRef(owner))).data();
  const deletedText = '삭제된 메시지입니다.';
  const tombstone = { text: deletedText, deletedAt: serverTimestamp() };

  await assertFails(updateDoc(messageRef(requester), tombstone));
  await assertFails(updateDoc(roomRef(requester), { lastMessage: deletedText }));
  const deleteLatest = (actor, changes = {}) => {
    const batch = writeBatch(actor);
    batch.update(messageRef(actor), { ...tombstone, ...changes });
    batch.update(roomRef(actor), { lastMessage: deletedText });
    return batch.commit();
  };
  await assertFails(deleteLatest(owner));
  await assertFails(deleteLatest(db('b', false)));
  await assertFails(deleteLatest(requester, { senderId: 'a' }));
  await assertSucceeds(deleteLatest(requester));
  await assertFails(updateDoc(messageRef(requester), { text: '복구' }));

  const message = (await getDoc(messageRef(owner))).data();
  const summary = (await getDoc(roomRef(owner))).data();
  if (message.text !== deletedText || summary.lastMessage !== deletedText
      || !summary.updatedAt.isEqual(original.updatedAt)) {
    throw new Error('본문과 미리보기는 삭제 표시로 바꾸고 대화 순서는 유지해야 합니다.');
  }
  await assertSucceeds(sendChat(owner, { messageId: replyId, senderId: 'a' }));
});
