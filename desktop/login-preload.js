const { contextBridge, ipcRenderer } = require('electron');
contextBridge.exposeInMainWorld('udo', { login: (user, pass) => ipcRenderer.send('login', { user, pass }) });
