/* ---------------------------------------------------------
 * Click / Input / Keyboard Delegation
 * --------------------------------------------------------- */
document.addEventListener('click', (ev) => {
  const themeSwatch = ev.target.closest('[data-set-theme]');
  if (themeSwatch) {
    setTheme(themeSwatch.dataset.setTheme);
    return;
  }

  const stageBtn = ev.target.closest('[data-stage-mode]');
  if (stageBtn) {
    stageMode = stageBtn.dataset.stageMode;
    activeScenario = stageMode === 'overview' ? 'overview' : 'hosts';
    renderStage();
    return;
  }

  const scenBtn = ev.target.closest('[data-scenario]');
  if (scenBtn) {
    applyScenario(scenBtn.dataset.scenario);
    return;
  }

  const globalBtn = ev.target.closest('[data-global]');
  if (globalBtn) {
    const g = globalBtn.dataset.global;
    if (g === 'toggle-opaque') {
      glassTransparency = glassTransparency === 0 ? 36 : 0;
      applyAppearanceSettings();
    }
    if (g === 'toggle-large') {
      const nextMap = { 12: 13, 13: 15, 14: 16, 15: 18, 16: 18, 18: 13 };
      termFontPx = nextMap[termFontPx] || 15;
      applyAppearanceSettings();
    }
    if (g === 'toggle-hwkb') document.body.classList.toggle('hw-kb-mode');
    if (g === 'reset') {
      document.body.classList.remove('hw-kb-mode', 'frameless-mode');
      stageMode = 'overview';
      activeScenario = 'overview';
      currentFont = 'jetbrains';
      termFontPx = 13;
      glassTransparency = 36;
      setTheme('default');
      resetAll();
      return;
    }
    renderStage();
    return;
  }

  const slotEl = ev.target.closest('[data-slot]');
  if (!slotEl) return;
  const idx = Number(slotEl.dataset.slot);
  const d = devices[idx];

  const stepBtn = ev.target.closest('[data-cursor-step]');
  if (stepBtn) {
    stepTerminalCursor(idx, Number(stepBtn.dataset.cursorStep), 0);
    return;
  }

  if (ev.target.closest('[data-space-scrub]')) return;

  const btn = ev.target.closest('button, [data-action], [data-nvim-line]');
  if (!btn || btn.disabled) return;
  if (settingsClick(btn, d, idx, slotEl) ||
      hostsClick(btn, d, idx, slotEl) ||
      hostEditorClick(btn, d, idx, slotEl) ||
      hostsGroupsClick(btn, d, idx, slotEl) ||
      connectionClick(btn, d, idx, slotEl) ||
      tunnelsClick(btn, d, idx, slotEl) ||
      connectionRecoveryClick(btn, d, idx, slotEl) ||
      filesClick(btn, d, idx, slotEl) ||
      connectionTrustClick(btn, d, idx, slotEl) ||
      keysClick(btn, d, idx, slotEl) ||
      connectionQuickClick(btn, d, idx, slotEl) ||
      filesPreviewClick(btn, d, idx, slotEl) ||
      terminalClick(btn, d, idx, slotEl) ||
      fileBrowserClick(btn, d, idx, slotEl) ||
      keyTabsClick(btn, d, idx, slotEl) ||
      hostAuthClick(btn, d, idx, slotEl) ||
      jumpHostsClick(btn, d, idx, slotEl) ||
      highlightsClick(btn, d, idx, slotEl)) return;

  if (btn.dataset.action === 'close-overlay') {
    if (d.pendingConnect) wipePendingConnectSecrets(d.pendingConnect);
    d.popover = null;
    d.sheet = null;
    d.pendingConnect = null;
    renderSlot(idx);
    return;
  }
  settingsAction(btn, d, idx, slotEl) ||
    hostsAction(btn, d, idx, slotEl) ||
    filesAction(btn, d, idx, slotEl) ||
    connectionAction(btn, d, idx, slotEl) ||
    hostEditorAction(btn, d, idx, slotEl) ||
    jumpHostsAction(btn, d, idx, slotEl) ||
    highlightsAction(btn, d, idx, slotEl) ||
    terminalAction(btn, d, idx, slotEl) ||
    keysAction(btn, d, idx, slotEl) ||
    tunnelsAction(btn, d, idx, slotEl);
});

document.addEventListener('input', (ev) => {
  const slotEl = ev.target.closest('[data-slot]');
  if (!slotEl) return;
  const idx = Number(slotEl.dataset.slot);
  const d = devices[idx];
  if (tunnelsInput(ev, d, idx, slotEl)) return;
  if (hostsInput(ev, d, idx, slotEl)) return;
  if (filesInput(ev, d, idx, slotEl)) return;
  if (terminalInput(ev, d, idx, slotEl)) return;
  if (hostEditorInput(ev, d, idx, slotEl)) return;
  if (settingsInput(ev, d, idx, slotEl)) return;
  if (groupFieldsInput(ev, d, idx, slotEl)) return;
  if (connectionInput(ev, d, idx, slotEl)) return;
  if (keysInput(ev, d, idx, slotEl)) return;
  if (quickConnectionInput(ev, d, idx, slotEl)) return;
  if (jumpHostsInput(ev, d, idx, slotEl)) return;
  if (highlightsInput(ev, d, idx, slotEl)) return;
  targetFieldsInput(ev, d, idx, slotEl);
});

document.addEventListener('focusout', (ev) => {
  if (ev.target.matches('[data-font-px-input]')) {
    const parsed = parseFloat(ev.target.value);
    termFontPx = Number.isNaN(parsed) ? 13 : Math.max(8, Math.min(32, +parsed.toFixed(1)));
    ev.target.value = String(termFontPx);
    applyAppearanceSettings();
    renderStage();
  } else if (ev.target.matches('[data-opacity-input]')) {
    const parsed = parseInt(ev.target.value, 10);
    glassTransparency = Number.isNaN(parsed) ? 36 : Math.max(0, Math.min(100, parsed));
    ev.target.value = String(glassTransparency);
    applyAppearanceSettings();
    renderStage();
  }
});

document.addEventListener('keydown', (ev) => {
  const slotEl = ev.target.closest('[data-slot]');
  if (!slotEl) return;
  const idx = Number(slotEl.dataset.slot);
  const d = devices[idx];

  if (ev.target.matches('[data-new-group-input]') && ev.key === 'Enter') {
    ev.preventDefault();
    slotEl.querySelector('[data-action="add-host-group"]')?.click();
    return;
  }

  if (ev.target.matches('[data-rename-group-input]')) {
    if (ev.key === 'Enter') {
      ev.preventDefault();
      slotEl.querySelector('[data-group-save]')?.click();
    } else if (ev.key === 'Escape') {
      ev.preventDefault();
      d.editingGroupIdx = null;
      d.groupError = '';
      renderSlot(idx);
    }
    return;
  }

  if (ev.target.matches('[data-form-new-group-input]') && ev.key === 'Enter') {
    ev.preventDefault();
    slotEl.querySelector('[data-action="confirm-form-new-group"]')?.click();
    return;
  }

  if (ev.target.matches('[data-sheet-new-group-input]') && ev.key === 'Enter') {
    ev.preventDefault();
    slotEl.querySelector('[data-action="confirm-sheet-new-group"]')?.click();
    return;
  }

  if (ev.target.matches('[data-unlock-passphrase-input]') && ev.key === 'Enter') {
    ev.preventDefault();
    slotEl.querySelector('[data-action="confirm-key-unlock"]')?.click();
    return;
  }

  if (ev.target.matches('[data-conn-password-input]') && ev.key === 'Enter') {
    ev.preventDefault();
    slotEl.querySelector('[data-action="confirm-conn-password"]')?.click();
    return;
  }

  if (ev.target.matches('[data-kbi-input]') && ev.key === 'Enter') {
    ev.preventDefault();
    slotEl.querySelector('[data-action="submit-kbi-round"]')?.click();
    return;
  }

  if (ev.target.matches('[data-quick-ssh-input]') && ev.key === 'Enter') {
    ev.preventDefault();
    const targetAction = d.sheet?.type === 'quicksftp' ? 'exec-quick-sftp' : 'exec-quick-ssh';
    slotEl.querySelector(`[data-action="${targetAction}"]`)?.click();
    return;
  }

  if (ev.target.matches('[data-hidden-shell-input]')) {
    if (ev.key === 'Enter') {
      ev.preventDefault();
      executeShellCommand(idx);
      document.querySelector(`[data-slot="${idx}"] [data-hidden-shell-input]`)?.focus();
    } else if (ev.key === 'ArrowLeft') {
      ev.preventDefault();
      stepTerminalCursor(idx, -1, 0);
    } else if (ev.key === 'ArrowRight') {
      ev.preventDefault();
      stepTerminalCursor(idx, 1, 0);
    }
  }
});

resetAll();
