angular.module('beamng.apps')
.directive('robinSpeedLimiter', [function () {
  return {
    template: '<div class="rsl-root" style="width:100%;height:100%;"></div>',
    replace: true,
    restrict: 'EA',
    link: function (scope, element) {
      'use strict';
      var root = element[0];
      var css =
        '.rsl{position:relative;width:100%;height:100%;box-sizing:border-box;padding:12px 14px;border-radius:18px;' +
        'background:linear-gradient(160deg,rgba(24,28,34,.92),rgba(12,14,18,.92));border:1px solid rgba(255,255,255,.09);' +
        'box-shadow:0 8px 24px rgba(0,0,0,.45);display:flex;gap:14px;align-items:center;font-family:"Segoe UI",Arial,sans-serif;color:#e9edf2;user-select:none}' +
        '.rsl *{box-sizing:border-box}' +
        '.rsl-sign{flex:none;width:104px;height:104px;border-radius:50%;background:#fff;border:11px solid #d92a2a;display:flex;flex-direction:column;' +
        'align-items:center;justify-content:center;color:#111;transition:filter .3s,opacity .3s,box-shadow .3s;cursor:pointer}' +
        '.rsl-sign b{font-size:34px;line-height:1;font-weight:800;letter-spacing:-1px}' +
        '.rsl-sign i{font-style:normal;font-size:11px;font-weight:700;color:#555;margin-top:2px}' +
        '.rsl.off .rsl-sign{filter:grayscale(1);opacity:.45}' +
        '.rsl.lim .rsl-sign{animation:rslPulse 1s ease-in-out infinite}' +
        '@keyframes rslPulse{0%,100%{box-shadow:0 0 0 0 rgba(255,170,40,.0)}50%{box-shadow:0 0 0 6px rgba(255,170,40,.55)}}' +
        '.rsl-r{flex:1;display:flex;flex-direction:column;gap:8px;min-width:0}' +
        '.rsl-top{display:flex;align-items:center;justify-content:space-between;gap:8px}' +
        '.rsl-t{font-size:11px;font-weight:700;letter-spacing:.12em;color:#8b95a3}' +
        '.rsl-st{font-size:11px;font-weight:800;letter-spacing:.08em;padding:3px 8px;border-radius:20px;background:#2a3038;color:#9aa4b1}' +
        '.rsl.on .rsl-st{background:rgba(70,200,110,.18);color:#5fe08a}' +
        '.rsl.lim .rsl-st{background:rgba(255,170,40,.2);color:#ffb84a}' +
        '.rsl-sp{font-size:13px;color:#aeb7c2}.rsl-sp b{font-size:20px;color:#fff;font-weight:700;margin-right:3px}' +
        '.rsl-btns{display:flex;gap:5px}' +
        '.rsl-b{flex:1;height:30px;white-space:nowrap;border-radius:9px;border:1px solid rgba(255,255,255,.1);background:#222831;color:#e9edf2;font-size:15px;font-weight:800;' +
        'display:flex;align-items:center;justify-content:center;cursor:pointer;transition:background .15s,transform .08s}' +
        '.rsl-b:hover{background:#2d3540}.rsl-b:active{transform:scale(.94)}' +
        '.rsl-b.small{font-size:11px;letter-spacing:.06em}' +
        '.rsl.auto .rsl-ab{background:rgba(80,160,255,.22);border-color:rgba(110,180,255,.6);color:#bfe0ff}' +
        '.rsl-sign em{display:none;font-style:normal;font-size:9px;font-weight:800;letter-spacing:.1em;color:#2a6fd6;margin-bottom:1px}' +
        '.rsl.auto .rsl-sign em{display:block}' +
        '.rsl-b.pow{flex:1.3;font-size:11px;letter-spacing:.06em}' +
        '.rsl.on .rsl-b.pow{background:linear-gradient(150deg,#3fd47a,#1fa859);color:#062010;border-color:transparent}';
      root.innerHTML =
        '<style>' + css + '</style>' +
        '<div class="rsl off">' +
        '  <div class="rsl-sign" title="Click to switch km/h / mph"><em class="rsl-auto">AUTO</em><b class="rsl-lim">80</b><i class="rsl-u">km/h</i></div>' +
        '  <div class="rsl-r">' +
        '    <div class="rsl-top"><span class="rsl-t">SPEED LIMITER</span><span class="rsl-st">OFF</span></div>' +
        '    <div class="rsl-sp"><b class="rsl-cur">0</b><span class="rsl-cu">km/h</span></div>' +
        '    <div class="rsl-btns">' +
        '      <div class="rsl-b" data-a="down" title="Lower the limit by 5">&minus;</div>' +
        '      <div class="rsl-b" data-a="up" title="Raise the limit by 5">+</div>' +
        '      <div class="rsl-b small" data-a="set" title="Limit = the speed you drive now">SET</div>' +
        '      <div class="rsl-b small rsl-ab" data-a="auto" title="Follow the speed limit of the road">AUTO</div>' +
        '      <div class="rsl-b pow" data-a="toggle" title="Limiter on / off"><svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round"><path d="M12 3v8"/><path d="M6.3 6.8a8 8 0 1 0 11.4 0"/></svg></div>' +
        '    </div>' +
        '  </div>' +
        '</div>';
      var box = root.querySelector('.rsl');
      var q = function (s) { return root.querySelector(s); };
      var st = { enabled: false, limit: 80, units: 'kmh', limiting: false, auto: false };
      var speed = 0;

      function lua(code) { try { if (typeof bngApi !== 'undefined') bngApi.engineLua(code); } catch (e) {} }
      function conv(kmh) { return st.units === 'mph' ? kmh / 1.609344 : kmh; }
      function render() {
        var u = st.units === 'mph' ? 'mph' : 'km/h';
        q('.rsl-lim').textContent = Math.round(conv(st.limit));
        q('.rsl-u').textContent = u;
        q('.rsl-cu').textContent = u;
        q('.rsl-cur').textContent = Math.round(conv(speed * 3.6));
        box.className = 'rsl ' + (st.enabled ? 'on' : 'off') + (st.enabled && st.limiting ? ' lim' : '') + (st.auto ? ' auto' : '');
        q('.rsl-st').textContent = !st.enabled ? 'OFF' : st.limiting ? 'LIMITING' : 'ON';
      }
      root.addEventListener('click', function (ev) {
        var t = ev.target.closest ? ev.target.closest('[data-a]') : null;
        if (t) { lua('extensions.robinSpeedLimiter.' + ({ up: 'up', down: 'down', set: 'setToCurrent', toggle: 'toggle', auto: 'toggleAuto' })[t.getAttribute('data-a')] + '()'); return; }
        if (ev.target.closest && ev.target.closest('.rsl-sign')) lua('extensions.robinSpeedLimiter.toggleUnits()');
      });

      var streams = ['electrics'];
      try { StreamsManager.add(streams); } catch (e) {}
      scope.$on('$destroy', function () { try { StreamsManager.remove(streams); } catch (e) {} });
      scope.$on('streamsUpdate', function (event, s) {
        if (!s || !s.electrics) return;
        var v = s.electrics.airspeed != null ? s.electrics.airspeed : s.electrics.wheelspeed;
        speed = Math.abs(Number(v) || 0);
        q('.rsl-cur').textContent = Math.round(conv(speed * 3.6));
      });
      scope.$on('RobinSpeedLimiterState', function (event, d) {
        if (!d) return;
        st.enabled = !!d.enabled; st.limit = Number(d.limit) || st.limit; st.units = d.units === 'mph' ? 'mph' : 'kmh'; st.limiting = !!d.limiting; st.auto = !!d.auto;
        render();
      });
      render();
      lua('if extensions.robinSpeedLimiter then extensions.robinSpeedLimiter.requestState() end');
    }
  };
}]);
