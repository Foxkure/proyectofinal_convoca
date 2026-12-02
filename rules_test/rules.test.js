// Pruebas de firestore.rules contra el emulador local (no toca el proyecto real).
// Ejecutar con: npm test   (requiere Java y firebase-tools)
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp,
  addDoc,
  arrayUnion,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';

const ADMIN = 'admin-uid';
const MEMBER = 'member-uid';
const OUTSIDER = 'outsider-uid';
const GROUP = 'group1';
const EVENT = 'event1';
const CODE = 'ABC234';

let env;

const db = (uid) =>
  uid ? env.authenticatedContext(uid).firestore() : env.unauthenticatedContext().firestore();

const future = () => Timestamp.fromDate(new Date(Date.now() + 86400000));

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-convoca',
    firestore: { rules: readFileSync('../firestore.rules', 'utf8') },
  });
});

after(async () => env?.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const fs = ctx.firestore();
    await setDoc(doc(fs, 'groups', GROUP), {
      name: 'Grupo',
      description: '',
      inviteCode: CODE,
      createdBy: ADMIN,
      createdAt: Timestamp.now(),
      members: { [ADMIN]: 'admin', [MEMBER]: 'member' },
      memberIds: [ADMIN, MEMBER],
    });
    await setDoc(doc(fs, 'inviteCodes', CODE), { groupId: GROUP });
    await setDoc(doc(fs, 'events', EVENT), {
      groupId: GROUP,
      title: 'Evento',
      description: '',
      location: '',
      startsAt: future(),
      createdBy: ADMIN,
      createdAt: Timestamp.now(),
    });
  });
});

describe('users', () => {
  test('cada usuario escribe solo su documento', async () => {
    await assertSucceeds(setDoc(doc(db(MEMBER), 'users', MEMBER), { name: 'Ana', email: 'a@b.co' }));
    await assertFails(setDoc(doc(db(MEMBER), 'users', ADMIN), { name: 'X', email: 'x@b.co' }));
    await assertFails(getDoc(doc(db(null), 'users', MEMBER)));
  });
});

describe('groups', () => {
  test('crear grupo como único admin', async () => {
    const fs = db(OUTSIDER);
    const batch = writeBatch(fs);
    batch.set(doc(fs, 'groups', 'g2'), {
      name: 'Nuevo', description: '', inviteCode: 'ZZZ999', createdBy: OUTSIDER,
      createdAt: serverTimestamp(), members: { [OUTSIDER]: 'admin' }, memberIds: [OUTSIDER],
    });
    batch.set(doc(fs, 'inviteCodes', 'ZZZ999'), { groupId: 'g2' });
    await assertSucceeds(batch.commit());
  });

  test('no se puede crear un grupo agregando a otros miembros', async () => {
    await assertFails(setDoc(doc(db(OUTSIDER), 'groups', 'g3'), {
      name: 'Malo', description: '', inviteCode: 'ZZZ998', createdBy: OUTSIDER,
      createdAt: serverTimestamp(), members: { [OUTSIDER]: 'admin', [MEMBER]: 'admin' },
      memberIds: [OUTSIDER, MEMBER],
    }));
  });

  test('solo miembros leen el grupo', async () => {
    await assertSucceeds(getDoc(doc(db(MEMBER), 'groups', GROUP)));
    await assertFails(getDoc(doc(db(OUTSIDER), 'groups', GROUP)));
  });

  test('consulta "mis grupos" con arrayContains', async () => {
    const fs = db(MEMBER);
    await assertSucceeds(getDocs(query(collection(fs, 'groups'), where('memberIds', 'array-contains', MEMBER))));
    await assertFails(getDocs(collection(fs, 'groups')));
  });

  test('códigos: get sí, list no', async () => {
    await assertSucceeds(getDoc(doc(db(OUTSIDER), 'inviteCodes', CODE)));
    await assertFails(getDocs(collection(db(OUTSIDER), 'inviteCodes')));
  });

  test('unirse a sí mismo como member', async () => {
    await assertSucceeds(updateDoc(doc(db(OUTSIDER), 'groups', GROUP), {
      [`members.${OUTSIDER}`]: 'member', memberIds: arrayUnion(OUTSIDER),
    }));
  });

  test('no se puede unir como admin ni agregar a otro', async () => {
    await assertFails(updateDoc(doc(db(OUTSIDER), 'groups', GROUP), {
      [`members.${OUTSIDER}`]: 'admin', memberIds: arrayUnion(OUTSIDER),
    }));
    await assertFails(updateDoc(doc(db(OUTSIDER), 'groups', GROUP), {
      'members.someone': 'member', memberIds: arrayUnion('someone'),
    }));
  });

  test('un member no puede ascenderse a admin', async () => {
    await assertFails(updateDoc(doc(db(MEMBER), 'groups', GROUP), { [`members.${MEMBER}`]: 'admin' }));
  });

  test('admin edita nombre; member no', async () => {
    await assertSucceeds(updateDoc(doc(db(ADMIN), 'groups', GROUP), { name: 'Renombrado' }));
    await assertFails(updateDoc(doc(db(MEMBER), 'groups', GROUP), { name: 'Hack' }));
  });
});

describe('events', () => {
  const eventsOf = (fs) => query(collection(fs, 'events'), where('groupId', '==', GROUP));
  const newEvent = (uid) => ({
    groupId: GROUP, title: 'Fiesta', description: '', location: 'Casa',
    startsAt: future(), createdBy: uid, createdAt: serverTimestamp(),
  });

  test('miembros listan eventos del grupo; externos no', async () => {
    await assertSucceeds(getDocs(eventsOf(db(MEMBER))));
    await assertFails(getDocs(eventsOf(db(OUTSIDER))));
    await assertFails(getDoc(doc(db(OUTSIDER), 'events', EVENT)));
  });

  test('solo admins crean eventos', async () => {
    await assertSucceeds(addDoc(collection(db(ADMIN), 'events'), newEvent(ADMIN)));
    await assertFails(addDoc(collection(db(MEMBER), 'events'), newEvent(MEMBER)));
    await assertFails(addDoc(collection(db(OUTSIDER), 'events'), newEvent(OUTSIDER)));
  });

  test('solo admins editan eventos y no pueden moverlos de grupo', async () => {
    await assertSucceeds(updateDoc(doc(db(ADMIN), 'events', EVENT), { title: 'Nuevo título', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(MEMBER), 'events', EVENT), { title: 'Hack' }));
    await assertFails(updateDoc(doc(db(ADMIN), 'events', EVENT), { groupId: 'otro' }));
  });

  test('título vacío es rechazado', async () => {
    await assertFails(addDoc(collection(db(ADMIN), 'events'), { ...newEvent(ADMIN), title: '' }));
  });
});

describe('rsvps', () => {
  const rsvp = (fs, uid, status = 'yes') =>
    setDoc(doc(fs, 'events', EVENT, 'rsvps', uid), { status, name: 'N', updatedAt: serverTimestamp() });

  test('miembro responde por sí mismo', async () => {
    await assertSucceeds(rsvp(db(MEMBER), MEMBER));
    await assertSucceeds(rsvp(db(MEMBER), MEMBER, 'maybe'));
    await assertSucceeds(deleteDoc(doc(db(MEMBER), 'events', EVENT, 'rsvps', MEMBER)));
  });

  test('no puede responder por otro ni con estado inválido', async () => {
    await assertFails(rsvp(db(MEMBER), ADMIN));
    await assertFails(rsvp(db(MEMBER), MEMBER, 'quizas'));
  });

  test('externos no responden ni leen', async () => {
    await assertFails(rsvp(db(OUTSIDER), OUTSIDER));
    await assertFails(getDocs(collection(db(OUTSIDER), 'events', EVENT, 'rsvps')));
    await assertSucceeds(getDocs(collection(db(MEMBER), 'events', EVENT, 'rsvps')));
  });
});

describe('announcements', () => {
  const post = (fs, uid) =>
    addDoc(collection(fs, 'events', EVENT, 'announcements'), {
      text: 'Hola', authorId: uid, authorName: 'N', createdAt: serverTimestamp(),
    });

  test('solo admins publican', async () => {
    await assertSucceeds(post(db(ADMIN), ADMIN));
    await assertFails(post(db(MEMBER), MEMBER));
  });

  test('miembros leen; externos no', async () => {
    await assertSucceeds(getDocs(collection(db(MEMBER), 'events', EVENT, 'announcements')));
    await assertFails(getDocs(collection(db(OUTSIDER), 'events', EVENT, 'announcements')));
  });
});
