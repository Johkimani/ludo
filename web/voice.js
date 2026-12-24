(() => {
  const state = {
    joined: false,
    signalingJoined: false,
    signalingError: null,
    signalingTimer: null,
    muted: false,
    clientId: null,
    peers: new Map(), // peerId -> { pc, initiator, ... } (full mesh)
    remoteMuted: new Map(), // peerId -> muted (broadcast by the room server)
    pendingIce: new Map(), // peerId -> candidates received before remote description
    localStream: null,
    audioEls: new Map(),
    audioCtx: null,
    analyser: null,
    levelTimer: null,
    level: 0,
    speaking: false,
    rtcConfig: null,
    turnAvailable: false,
    wakeLock: null,
  };

  const fallbackRtcConfig = { iceServers: [{ urls: ['stun:stun.l.google.com:19302', 'stun:stun1.l.google.com:19302'] }] };

  function emit() {
    const detail = {
      joined: state.joined,
      signalingJoined: state.signalingJoined,
      signalingError: state.signalingError,
      muted: state.muted,
      peers: Array.from(state.peers.entries()).map(([id, entry]) => ({
        id,
        state: entry.pc.connectionState || 'new',
        iceState: entry.pc.iceConnectionState || 'new',
        signalingState: entry.pc.signalingState || 'stable',
      })),
      connected: Array.from(state.peers.values()).some(entry => entry.pc.connectionState === 'connected'),
      connectedPeerCount: Array.from(state.peers.values()).filter(entry => entry.pc.connectionState === 'connected').length,
      mutedPeers: Array.from(state.remoteMuted.entries()).filter(([, muted]) => muted).map(([id]) => id),
      audioEnabled: !!state.localStream,
      turnAvailable: state.turnAvailable,
      level: state.level,
      speaking: state.speaking,
    };
    try { window.ludoVoiceOnState && window.ludoVoiceOnState(JSON.stringify(detail)); } catch (_) {}
  }

  function send(msg) {
    try { window.ludoVoiceOnSend && window.ludoVoiceOnSend(JSON.stringify(msg)); } catch (_) {}
  }

  // Keep the call treated as active media while joined so browsers are less
  // likely to suspend a backgrounded/hidden Ludo tab. The mic is only ever
  // disabled by toggleMute(), hangup, or closing the page — never on hide.
  function setMediaSession() {
    try {
      if (!('mediaSession' in navigator)) return;
      if (state.joined) {
        if (typeof MediaMetadata !== 'undefined' && !navigator.mediaSession.metadata) {
          navigator.mediaSession.metadata = new MediaMetadata({
            title: 'Ludo voice call',
            artist: 'Playing with friends',
          });
        }
        navigator.mediaSession.playbackState = 'playing';
        try {
          navigator.mediaSession.setActionHandler('play', () => { if (state.muted) toggleMute(); });
          navigator.mediaSession.setActionHandler('pause', () => { if (!state.muted) toggleMute(); });
          navigator.mediaSession.setActionHandler('stop', () => { leave(true); });
        } catch (_) {}
      } else {
        navigator.mediaSession.playbackState = 'none';
        navigator.mediaSession.metadata = null;
      }
    } catch (_) {}
  }

  async function acquireWakeLock() {
    try {
      if (!state.joined || state.wakeLock || document.visibilityState !== 'visible') return;
      if (!('wakeLock' in navigator)) return;
      state.wakeLock = await navigator.wakeLock.request('screen');
      state.wakeLock.addEventListener('release', () => { state.wakeLock = null; });
    } catch (_) {}
  }

  async function releaseWakeLock() {
    try {
      if (state.wakeLock) await state.wakeLock.release();
    } catch (_) {}
    state.wakeLock = null;
  }

  function armSignalingTimeout() {
    if (state.signalingTimer) clearTimeout(state.signalingTimer);
    state.signalingTimer = setTimeout(() => {
      state.signalingTimer = null;
      if (state.joined && !state.signalingJoined) {
        state.signalingError = 'No server acknowledgment; game WebSocket may be disconnected.';
        emit();
      }
    }, 8000);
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
    state.pendingIce.delete(peerId);
    state.remoteMuted.delete(peerId);
    const entry = state.peers.get(peerId);
    if (entry) {
      if (entry.restartTimer) clearTimeout(entry.restartTimer);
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

  async function startLevelMeter(stream) {
    stopLevelMeter();
    try {
      const Ctx = window.AudioContext || window.webkitAudioContext;
      if (!Ctx) return;
      state.audioCtx = new Ctx();
      if (state.audioCtx.state === 'suspended') {
        await state.audioCtx.resume();
      }
      const source = state.audioCtx.createMediaStreamSource(stream);
      state.analyser = state.audioCtx.createAnalyser();
      state.analyser.fftSize = 512;
      source.connect(state.analyser);
      // Keep the analyser graph actively pulled without feeding the microphone
      // back to speakers (avoids echo while allowing level metering on desktop).
      const silent = state.audioCtx.createGain();
      silent.gain.value = 0;
      state.analyser.connect(silent);
      silent.connect(state.audioCtx.destination);
      const data = new Uint8Array(state.analyser.fftSize);
      state.levelTimer = setInterval(() => {
        if (!state.analyser) return;
        state.analyser.getByteTimeDomainData(data);
        let sum = 0;
        for (let i = 0; i < data.length; i++) {
          const v = (data[i] - 128) / 128;
          sum += v * v;
        }
        const rms = Math.sqrt(sum / data.length);
        state.level = Math.min(1, rms * 6);
        const speaking = !state.muted && state.level > 0.035;
        state.speaking = speaking;
        emit();
      }, 100);
    } catch (error) {
      state.speaking = false;
      emit();
      console.warn('Ludo voice meter failed to start:', error);
    }
  }

  async function ensureLocalStream() {
    if (state.localStream) return state.localStream;
    state.localStream = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: true, noiseSuppression: true, autoGainControl: true }, video: false });
    state.localStream.getAudioTracks().forEach(t => { t.enabled = !state.muted; });
    await startLevelMeter(state.localStream);
    return state.localStream;
  }

  async function restartIce(peerId) {
    const entry = state.peers.get(peerId);
    if (!entry || !state.joined || entry.restartAttempts >= 3) return;
    if (entry.pc.signalingState !== 'stable') return;
    entry.restartAttempts++;
    try {
      const offer = await entry.pc.createOffer({ iceRestart: true });
      await entry.pc.setLocalDescription(offer);
      send({
        type: 'rtc_offer',
        toClientId: peerId,
        sdp: {
          type: entry.pc.localDescription.type,
          sdp: entry.pc.localDescription.sdp,
        },
      });
      emit();
    } catch (error) {
      console.warn('Ludo voice ICE restart failed:', error);
    }
  }

  function scheduleIceRecovery(peerId) {
    const entry = state.peers.get(peerId);
    if (!entry || entry.restartTimer || !state.joined || entry.recoveryAttempts >= 3) return;
    entry.restartTimer = setTimeout(async () => {
      entry.restartTimer = null;
      if (!state.joined || !state.peers.has(peerId)) return;
      entry.recoveryAttempts++;
      const connection = entry.pc.connectionState;
      const ice = entry.pc.iceConnectionState;
      if (connection === 'connected' || ice === 'connected' || ice === 'completed') return;
      if (entry.initiator) {
        await restartIce(peerId);
      } else {
        send({ type: 'rtc_restart_request', toClientId: peerId });
      }
      if (entry.recoveryAttempts < 3) {
        entry.restartTimer = setTimeout(() => {
          entry.restartTimer = null;
          scheduleIceRecovery(peerId);
        }, 8000);
      }
    }, 2500);
  }

  async function loadRtcConfig() {
    state.turnAvailable = false;
    try {
      const response = await fetch('/turn-credentials', { cache: 'no-store' });
      if (!response.ok) throw new Error(`TURN credentials unavailable (${response.status})`);
      const config = await response.json();
      if (!Array.isArray(config.iceServers) || config.iceServers.length === 0) {
        throw new Error('TURN credential response has no ICE servers');
      }
      state.rtcConfig = { iceServers: config.iceServers };
      state.turnAvailable = config.iceServers.some(server => {
        const urls = Array.isArray(server.urls) ? server.urls : [server.urls];
        return urls.some(url => typeof url === 'string' && url.startsWith('turn:'));
      });
    } catch (error) {
      state.rtcConfig = fallbackRtcConfig;
      console.warn('Ludo voice using STUN fallback:', error);
    }
    emit();
  }

  function makePc(peerId) {
    const pc = new RTCPeerConnection(state.rtcConfig || fallbackRtcConfig);
    pc.onicecandidate = (e) => {
      if (e.candidate) send({ type: 'rtc_ice', toClientId: peerId, candidate: e.candidate.toJSON ? e.candidate.toJSON() : e.candidate });
    };
    pc.ontrack = (e) => {
      const el = ensureAudioEl(peerId);
      el.srcObject = e.streams[0];
      const p = el.play();
      if (p && p.catch) p.catch(() => {});
    };
    const onStateChange = () => {
      const entry = state.peers.get(peerId);
      if (entry && (pc.connectionState === 'connected' || pc.iceConnectionState === 'connected' || pc.iceConnectionState === 'completed')) {
        entry.recoveryAttempts = 0;
        entry.restartAttempts = 0;
        if (entry.restartTimer) {
          clearTimeout(entry.restartTimer);
          entry.restartTimer = null;
        }
      } else if (pc.connectionState === 'disconnected' || pc.connectionState === 'failed' || pc.iceConnectionState === 'disconnected' || pc.iceConnectionState === 'failed') {
        scheduleIceRecovery(peerId);
      }
      emit();
    };
    pc.onconnectionstatechange = onStateChange;
    pc.oniceconnectionstatechange = onStateChange;
    return pc;
  }

  async function getOrCreatePeer(peerId, initiator) {
    let entry = state.peers.get(peerId);
    // A peer that left and rejoined (or whose connection was closed after a
    // failure) needs a fresh RTCPeerConnection; reusing a closed one throws.
    if (entry && entry.pc.connectionState === 'closed') {
      closePeer(peerId);
      entry = null;
    }
    if (!entry) {
      const pc = makePc(peerId);
      const stream = await ensureLocalStream();
      stream.getTracks().forEach(track => pc.addTrack(track, stream));
      entry = {
        pc,
        initiator,
        restartTimer: null,
        restartAttempts: 0,
        recoveryAttempts: 0,
      };
      state.peers.set(peerId, entry);
    } else {
      entry.initiator = initiator;
    }
    return entry;
  }

  async function ensurePeer(peerId, initiator) {
    const entry = await getOrCreatePeer(peerId, initiator);
    // Only the deterministic initiator offers, and only before any remote
    // description exists. Renegotiation/ICE-restart offers are sent by
    // restartIce(), so re-joining an established pair must not re-offer.
    if (initiator && entry.pc.signalingState === 'stable' && !entry.pc.remoteDescription) {
      const offer = await entry.pc.createOffer();
      await entry.pc.setLocalDescription(offer);
      send({ type: 'rtc_offer', toClientId: peerId, sdp: { type: entry.pc.localDescription.type, sdp: entry.pc.localDescription.sdp } });
    }
    return entry;
  }

  async function flushPendingIce(peerId, pc) {
    const candidates = state.pendingIce.get(peerId) || [];
    state.pendingIce.delete(peerId);
    for (const candidate of candidates) {
      try { await pc.addIceCandidate(new RTCIceCandidate(candidate)); } catch (error) {
        console.warn('Unable to apply queued voice ICE candidate:', error);
      }
    }
  }

  async function handleOffer(fromClientId, sdp) {
    if (!state.joined) return;
    await ensureLocalStream();
    const entry = await getOrCreatePeer(fromClientId, false);
    // Polite-peer rollback if we somehow have a local offer outstanding
    // (simultaneous restart/rejoin), so applying the remote offer can't throw.
    if (entry.pc.signalingState === 'have-local-offer') {
      try { await entry.pc.setLocalDescription({ type: 'rollback' }); } catch (_) {}
    }
    await entry.pc.setRemoteDescription(new RTCSessionDescription(sdp));
    await flushPendingIce(fromClientId, entry.pc);
    const answer = await entry.pc.createAnswer();
    await entry.pc.setLocalDescription(answer);
    send({ type: 'rtc_answer', toClientId: fromClientId, sdp: { type: entry.pc.localDescription.type, sdp: entry.pc.localDescription.sdp } });
    emit();
  }

  async function handleAnswer(fromClientId, sdp) {
    const entry = state.peers.get(fromClientId);
    if (!entry) return;
    await entry.pc.setRemoteDescription(new RTCSessionDescription(sdp));
    await flushPendingIce(fromClientId, entry.pc);
    emit();
  }

  async function handleIce(fromClientId, candidate) {
    if (!candidate) return;
    const entry = state.peers.get(fromClientId);
    if (!entry || !entry.pc.remoteDescription) {
      const queue = state.pendingIce.get(fromClientId) || [];
      queue.push(candidate);
      state.pendingIce.set(fromClientId, queue);
      return;
    }
    try { await entry.pc.addIceCandidate(new RTCIceCandidate(candidate)); } catch (error) {
      console.warn('Unable to apply voice ICE candidate:', error);
    }
  }

  async function join(clientId) {
    state.clientId = clientId;
    await ensureLocalStream();
    await loadRtcConfig();
    state.joined = true;
    state.signalingJoined = false;
    state.signalingError = null;
    send({ type: 'call_join' });
    armSignalingTimeout();
    setMediaSession();
    acquireWakeLock();
    emit();
    return true;
  }

  // Re-announce call membership after the game WebSocket reconnects (for
  // example after the phone/OS froze this tab in the background). The server
  // drops call membership on disconnect, so without this the peer
  // connections can never renegotiate again.
  async function resync() {
    if (!state.joined) return false;
    state.signalingJoined = false;
    state.signalingError = null;
    send({ type: 'call_join' });
    armSignalingTimeout();
    setMediaSession();
    acquireWakeLock();
    emit();
    return true;
  }

  async function leave(notifyServer = true) {
    state.joined = false;
    state.signalingJoined = false;
    state.signalingError = null;
    if (state.signalingTimer) { clearTimeout(state.signalingTimer); state.signalingTimer = null; }
    for (const peerId of Array.from(state.peers.keys())) closePeer(peerId);
    state.pendingIce.clear();
    state.remoteMuted.clear();
    if (state.localStream) {
      state.localStream.getTracks().forEach(t => { try { t.stop(); } catch (_) {} });
      state.localStream = null;
    }
    stopLevelMeter();
    releaseWakeLock();
    if (notifyServer) send({ type: 'call_leave' });
    setMediaSession();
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
      state.signalingJoined = true;
      state.signalingError = null;
      if (state.signalingTimer) { clearTimeout(state.signalingTimer); state.signalingTimer = null; }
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
      if (msg.clientId) state.remoteMuted.set(msg.clientId, msg.muted === true);
      emit();
    } else if (type === 'rtc_offer') {
      await handleOffer(msg.fromClientId, msg.sdp);
    } else if (type === 'rtc_answer') {
      await handleAnswer(msg.fromClientId, msg.sdp);
    } else if (type === 'rtc_ice') {
      await handleIce(msg.fromClientId, msg.candidate);
    } else if (type === 'rtc_restart_request') {
      const entry = state.peers.get(msg.fromClientId);
      if (entry && entry.initiator) await restartIce(msg.fromClientId);
    }
  }

  // Switching tabs/apps must not mute the call: tracks stay enabled while
  // hidden (only toggleMute/hangup/close changes that). On return, resume
  // the meter context, re-apply the user's own mute choice, and reacquire
  // the wake lock/media session.
  document.addEventListener('visibilitychange', async () => {
    if (!state.joined) return;
    if (document.visibilityState === 'visible') {
      try {
        if (state.audioCtx && state.audioCtx.state === 'suspended') await state.audioCtx.resume();
      } catch (_) {}
      if (state.localStream) {
        state.localStream.getAudioTracks().forEach(t => { t.enabled = !state.muted; });
      }
      setMediaSession();
      acquireWakeLock();
      emit();
    } else {
      setMediaSession();
    }
  });

  window.ludoVoice = { join, leave, resync, toggleMute, handleSignal, getState: () => ({ joined: state.joined, signalingJoined: state.signalingJoined, signalingError: state.signalingError, muted: state.muted, peers: Array.from(state.peers.keys()), connectedPeerCount: Array.from(state.peers.values()).filter(entry => entry.pc.connectionState === 'connected').length, mutedPeers: Array.from(state.remoteMuted.entries()).filter(([, muted]) => muted).map(([id]) => id), level: state.level, speaking: state.speaking, turnAvailable: state.turnAvailable }) };
})();
