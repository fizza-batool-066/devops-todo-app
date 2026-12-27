const $ = (selector) => document.querySelector(selector);

function show(loggedIn) {
  $('#login-form').hidden = loggedIn;
  $('#board').hidden = !loggedIn;
}

async function api(path, method = 'GET', body) {
  const token = sessionStorage.getItem('token');
  const res = await fetch(`/api${path}`, {
    method,
    headers: { 'content-type': 'application/json', ...(token && { authorization: `Bearer ${token}` }) },
    body: body && JSON.stringify(body),
  });
  const data = res.status === 204 ? null : await res.json().catch(() => null);
  if (!res.ok) {
    if (res.status === 401) {
      sessionStorage.removeItem('token');
      show(false);
    }
    throw new Error(data?.error ?? `Request failed (${res.status})`);
  }
  return data;
}

// Runs an action and shows its error on the page instead of failing silently.
async function run(action) {
  $('#error').textContent = '';
  try {
    await action();
  } catch (error) {
    $('#error').textContent = error.message;
  }
}

function button(label, onClick) {
  const element = document.createElement('button');
  element.type = 'button';
  element.textContent = label;
  element.addEventListener('click', () => run(onClick));
  return element;
}

async function refresh() {
  const tasks = await api('/tasks');
  $('#tasks').replaceChildren(...tasks.map((task) => {
    const item = document.createElement('li');
    const title = document.createElement('span');
    title.textContent = task.title; // textContent keeps any HTML in a title as plain text
    item.classList.toggle('done', task.done);
    item.append(
      title,
      button(task.done ? 'Undo' : 'Done', async () => {
        await api(`/tasks/${task.id}`, 'PATCH', { done: !task.done });
        await refresh();
      }),
      button('Delete', async () => {
        await api(`/tasks/${task.id}`, 'DELETE');
        await refresh();
      }),
    );
    return item;
  }));
  show(true);
}

$('#login-form').addEventListener('submit', (event) => {
  event.preventDefault();
  const form = event.target;
  run(async () => {
    const { token } = await api('/login', 'POST', Object.fromEntries(new FormData(form)));
    sessionStorage.setItem('token', token);
    form.reset();
    await refresh();
  });
});

$('#task-form').addEventListener('submit', (event) => {
  event.preventDefault();
  const form = event.target;
  run(async () => {
    await api('/tasks', 'POST', Object.fromEntries(new FormData(form)));
    form.reset();
    await refresh();
  });
});

$('#logout').addEventListener('click', () => {
  sessionStorage.removeItem('token');
  show(false);
});

if (sessionStorage.getItem('token')) run(refresh);
else show(false);
