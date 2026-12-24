(() => {
  const state = {
    joined: false,
    muted: false,
    clientId: null,
    peers: new Map(), // peerId -> { pc, stream }
    localStream: null,
    audioEls: new Map(),
    audioCtx: null,
    analyser: null,
    levelTimer: null,
    level: 0,
    speaking: false,
  };

  const rtcConfig = { iceServers: [{ urls: ['stun:stun.l.google.com:19302', 'stun:stun1.l.google.com:19302'] }] };

  function emit() {
    const detail = {
      joined: state.joined,
      muted: state.muted,
      peers: Array.from(state.peers.keys()),
      audioEnabled: !!state.localStream,
      level: state.level,
      speaking: state.speaking,
    };
    try { window.ludoVoiceOnState && window.ludoVoiceOnState(JSON.stringify(detail)); } catch (_) {}
  }

  function send(msg) {
    try { window.ludoVoiceOnSend && window.ludoVoiceOnSend(JSON.stringify(msg)); } catch (_) {}
  }

  function ensureAudioEl(peerId) {
    let el = state.audioEls.get(peerId);
    if (!el) {
      el = document.createElement('audio');
      el.autoplay = true;
      el.playsInline = true;
      el.dataset.peerId = peerId;
      el.style.display = 'none';
      document.body.appendChild(el);
      state.audioEls.set(peerId, el);
    }
    return el;
  }

  function closePeer(peerId) {
    const entry = state.peers.get(peerId);
    if (entry) {
      try { entry.pc.onicecandidate = null; entry.pc.ontrack = null; entry.pc.close(); } catch (_) {}
      state.peers.delete(peerId);
    }
    const el = state.audioEls.get(peerId);
    if (el) {
      try { el.srcObject = null; el.remove(); } catch (_) {}
      state.audioEls.delete(peerId);
    }
  }

  function stopLevelMeter() {
    if (state.levelTimer) { clearInterval(state.levelTimer); state.levelTimer = null; }
    if (state.audioCtx) { try { state.audioCtx.close(); } catch (_) {} state.audioCtx = null; }
    state.analyser = null;
    state.level = 0;
    state.speaking = false;
  }

  function startLevelMeter(stream) {
    stopLevelMeter();
    try {
      const Ctx = window.AudioContext || window.webkitAudioContext;
      if (!Ctx) return;
      state.audioCtx = new Ctx();
      if (state.audioCtx.state === 'suspended') { try { state.audioCtx.resume(); } catch (_) {} }
      const source = state.audioCtx.createMediaStreamSource(stream);
      state.analyser = state.audioCtx.createAnalyser();
      state.analyser.fftSize = 512;
      source.connect(state.analyser);
      const data = new Uint8Array(state.analyser.frequencyBinCount);
      state.levelTimer = setInterval(() => {
        if (!state.analyser) return;
        state.analyser.getByteTimeDomainData(data);
        let sum = 0;
        for (let i = 0; i < data.length; i++) {
          const v = (data[i] - 128) / 128;
          sum += v * v;
        }
        const rms = Math.sqrt(sum / data.length);
        state.level = Math.min(1, rms * 4);
        const speaking = !state.muted && state.level > 0.06;
        if (speaking !== state.speaking || Math.abs(state.level) >= 0) {
          state.speaking = speaking;
          emit();
        }
      }, 120);
    } catch (_) {}
  }

  async function ensureLocalStream() {
    if (state.localStream) return state.localStream;
    state.localStream = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: true, noiseSuppression: true, autoGainControl: true }, video: false });
    state.localStream.getAudioTracks().forEach(t => { t.enabled = !state.muted; });
    startLevelMeter(state.localStream);
    return state.localStream;
  }

  function makePc(peerId) {
    const pc = new RTCPeerConnection(rtcConfig);
    pc.onicecandidate = (e) => {
      if (e.candidate) send({ type: 'rtc_ice', toClientId: peerId, candidate: e.candidate.toJSON ? e.candidate.toJSON() : e.candidate });
    };
    pc.ontrack = (e) => {
      const el = ensureAudioEl(peerId);
      el.srcObject = e.streams[0];
      const p = el.play();
      if (p && p.catch) p.catch(() => {});
    };
    pc.onconnectionstatechange = () => {
      emit();
    };
    return pc;
  }

  async function ensurePeer(peerId, initiator) {
    let entry = state.peers.get(peerId);
    if (!entry) {
      const pc = makePc(peerId);
      const stream = await ensureLocalStream();
      stream.getTracks().forEach(track => pc.addTrack(track, stream));
      entry = { pc };
      state.peers.set(peerId, entry);
    }
    if (initiator) {
      const offer = await entry.pc.createOffer();
      await entry.pc.setLocalDescription(offer);
      send({ type: 'rtc_offer', toClientId: peerId, sdp: { type: entry.pc.localDescription.type, sdp: entry.pc.localDescription.sdp } });
    }
    return entry;
  }

  async function handleOffer(fromClientId, sdp) {
    if (!state.joined) return;
    await ensureLocalStream();
    let entry = state.peers.get(fromClientId);
    if (!entry) {
      const pc = makePc(fromClientId);
      const stream = state.localStream;
      stream.getTracks().forEach(track => pc.addTrack(track, stream));
      entry = { pc };
      state.peers.set(fromClientId, entry);
    }
    await entry.pc.setRemoteDescription(new RTCSessionDescription(sdp));
    const answer = await entry.pc.createAnswer();
    await entry.pc.setLocalDescription(answer);
    send({ type: 'rtc_answer', toClientId: fromClientId, sdp: { type: entry.pc.localDescription.type, sdp: entry.pc.localDescription.sdp } });
    emit();
  }

  async function handleAnswer(fromClientId, sdp) {
    const entry = state.peers.get(fromClientId);
    if (!entry) return;
    await entry.pc.setRemoteDescription(new RTCSessionDescription(sdp));
    emit();
  }

  async function handleIce(fromClientId, candidate) {
    const entry = state.peers.get(fromClientId);
    if (!entry || !candidate) return;
    try { await entry.pc.addIceCandidate(new RTCIceCandidate(candidate)); } catch (_) {}
  }

  async function join(clientId) {
    state.clientId = clientId;
    await ensureLocalStream();
    state.joined = true;
    send({ type: 'call_join' });
    emit();
    return true;
  }

  async function leave(notifyServer = true) {
    state.joined = false;
    for (const peerId of Array.from(state.peers.keys())) closePeer(peerId);
    if (state.localStream) {
      state.localStream.getTracks().forEach(t => { try { t.stop(); } catch (_) {} });
      state.localStream = null;
    }
    stopLevelMeter();
    if (notifyServer) send({ type: 'call_leave' });
    emit();
  }

  function toggleMute() {
    state.muted = !state.muted;
    if (state.localStream) state.localStream.getAudioTracks().forEach(t => { t.enabled = !state.muted; });
    if (state.joined) send({ type: 'call_mute', muted: state.muted });
    emit();
    return state.muted;
  }

  async function handleSignal(msg) {
    const type = msg.type;
    if (type === 'call_joined') {
      const peers = Array.isArray(msg.peers) ? msg.peers : [];
      for (const peerId of peers) {
        if (peerId === state.clientId) continue;
        const initiator = String(state.clientId) < String(peerId);
        await ensurePeer(peerId, initiator);
      }
      emit();
    } else if (type === 'call_peer_joined') {
      const peerId = msg.clientId;
      if (!state.joined || !peerId || peerId === state.clientId) return;
      const initiator = String(state.clientId) < String(peerId);
      await ensurePeer(peerId, initiator);
      emit();
    } else if (type === 'call_peer_left') {
      closePeer(msg.clientId);
      emit();
    } else if (type === 'call_peer_muted') {
      emit();
    } else if (type === 'rtc_offer') {
      await handleOffer(msg.fromClientId, msg.sdp);
    } else if (type === 'rtc_answer') {
      await handleAnswer(msg.fromClientId, msg.sdp);
    } else if (type === 'rtc_ice') {
      await handleIce(msg.fromClientId, msg.candidate);
    }
  }

  window.ludoVoice = { join, leave, toggleMute, handleSignal, getState: () => ({ joined: state.joined, muted: state.muted, peers: Array.from(state.peers.keys()), level: state.level, speaking: state.speaking }) };
})();
