// Compiles a dart2wasm-generated main module from `source` which can then
// be instantiated via the `instantiate` method.
//
// `source` needs to be a `Response` object (or promise thereof) e.g. created
// via the `fetch()` JS API.
export async function compileStreaming(source) {
  const builtins = {builtins: ['js-string'], importedStringConstants: ''};
  return new CompiledApp(
      await _compileStreaming(source, builtins), builtins);
}

// Compiles a dart2wasm-generated wasm module from `bytes` which is then
// instantiable via the `instantiate` method.
export async function compile(bytes) {
  const builtins = {builtins: ['js-string'], importedStringConstants: ''};
  return new CompiledApp(await WebAssembly.compile(bytes, builtins), builtins);
}

let _isCompileStreamingSupported;
async function _compileStreaming(source, builtins) {
  _isCompileStreamingSupported ??= WebAssembly.compileStreaming(
    new Response(
      new Uint8Array([0,97,115,109,1,0,0,0,1,4,1,96,0,0,2,23,1,14,119,97,115,109,58,106,115,45,115,116,114,105,110,103,4,99,97,115,116,0,0]),
      {headers: {'Content-Type': 'application/wasm'}},
    ),
    builtins,
  ).then(() => false, (e) => e instanceof WebAssembly.CompileError);
  if (await _isCompileStreamingSupported) {
    return WebAssembly.compileStreaming(source, builtins);
  }
  return WebAssembly.compile(await (await source).arrayBuffer(), builtins);
}

class CompiledApp {
  constructor(module, builtins) {
    this.module = module;
    this.builtins = builtins;
  }

  // The second argument is an options object containing:
  // `loadDeferredModules` is a JS function that takes an array of module names
  //   matching wasm files produced by the dart2wasm compiler. It also takes a
  //   callback that should be invoked for each loaded module with 2 arguments:
  //   (1) the module name, (2) the loaded module in a format supported by
  //   `WebAssembly.compile` or `WebAssembly.compileStreaming`. The callback
  //   returns a Promise that resolves when the module is instantiated.
  //   loadDeferredModules should return a Promise that resolves when all the
  //   modules have been loaded and the callback promises have resolved.
  // `loadDeferredId` is a JS function that takes load ID produced by the
  //   compiler when the `use-load-ids` option is passed. Each load ID maps to
  //   one or more wasm files as specified in the emitted JSON file. It also
  //   takes a callback that should be invoked for each loaded module with 2
  //   arguments: (1) the module name, (2) the loaded module in a format
  //   supported by `WebAssembly.compile` or `WebAssembly.compileStreaming`.
  //   The callback returns a Promise that resolves when the module is
  //   instantiated.
  //   loadDeferredId should return a Promise that resolves when all the
  //   modules have been loaded and the callback promises have resolved.
  async instantiate(additionalImports, {loadDeferredModules, loadDeferredId} = {}) {
    let dartInstance;

    // Prints to the console
    function printToConsole(value) {
      if (typeof dartPrint == "function") {
        dartPrint(value);
        return;
      }
      if (typeof console == "object" && typeof console.log != "undefined") {
        console.log(value);
        return;
      }
      if (typeof print == "function") {
        print(value);
        return;
      }

      throw "Unable to print message: " + value;
    }

    // A special symbol attached to functions that wrap Dart functions.
    const jsWrappedDartFunctionSymbol = Symbol("JSWrappedDartFunction");

    function finalizeWrapper(dartFunction, wrapped) {
      wrapped.dartFunction = dartFunction;
      wrapped[jsWrappedDartFunctionSymbol] = true;
      return wrapped;
    }

    // Imports
    const dart2wasm = {
            AB: (decoder, codeUnits) => decoder.decode(codeUnits),
      AC: Function.prototype.call.bind(DataView.prototype.setFloat64),
      AD: (o, i) => o[i],
      AE: s => {
        if (!/^\s*[+-]?(?:Infinity|NaN|(?:\.\d+|\d+(?:\.\d*)?)(?:[eE][+-]?\d+)?)\s*$/.test(s)) {
          return NaN;
        }
        return parseFloat(s);
      },
      AF: (x0,x1) => { x0.className = x1 },
      AG: (x0,x1) => x0.observe(x1),
      AH: x0 => x0.height,
      AI: x0 => x0.pop(),
      AJ: (x0,x1) => { x0.width = x1 },
      AK: x0 => x0.click(),
      AL: (x0,x1) => x0.removeItem(x1),
      B: s => printToConsole(s),
      BB: (o, start, length) => new Uint8Array(o.buffer, o.byteOffset + start, length),
      BC: o => o.byteOffset,
      BD: o => o.length,
      BE: (x0,x1) => x0.removeProperty(x1),
      BF: (x0,x1) => { x0.tabIndex = x1 },
      BG: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      BH: x0 => x0.width,
      BI: x0 => x0.tag,
      BJ: x0 => x0.style,
      BK: x0 => x0.remove(),
      BL: x0 => x0.localStorage,
      C: Function.prototype.call.bind(Number.prototype.toString),
      CB: () => new TextDecoder("utf-8", {fatal: true}),
      CC: o => o.buffer,
      CD: o => {
        if (o === undefined) return 1;
        var type = typeof o;
        if (type === 'boolean') return 2;
        if (type === 'number') return 3;
        if (type === 'string') return 4;
        if (o instanceof Array) return 5;
        if (ArrayBuffer.isView(o)) {
          if (o instanceof Int8Array) return 6;
          if (o instanceof Uint8Array) return 7;
          if (o instanceof Uint8ClampedArray) return 8;
          if (o instanceof Int16Array) return 9;
          if (o instanceof Uint16Array) return 10;
          if (o instanceof Int32Array) return 11;
          if (o instanceof Uint32Array) return 12;
          if (o instanceof Float32Array) return 13;
          if (o instanceof Float64Array) return 14;
          if (o instanceof DataView) return 15;
        }
        if (o instanceof ArrayBuffer) return 16;
        // Feature check for `SharedArrayBuffer` before doing a type-check.
        if (globalThis.SharedArrayBuffer !== undefined &&
            o instanceof SharedArrayBuffer) {
            return 17;
        }
        if (o instanceof Promise) return 18;
        return 19;
      },
      CE: (x0,x1) => x0.appendChild(x1),
      CF: (x0,x1) => { x0.action = x1 },
      CG: x0 => new ResizeObserver(x0),
      CH: x0 => x0.clientHeight,
      CI: x0 => x0.stop(),
      CJ: x0 => x0.sheet,
      CK: x0 => globalThis.URL.revokeObjectURL(x0),
      CL: (x0,x1) => x0.getItem(x1),
      D: Function.prototype.call.bind(BigInt.prototype.toString),
      DB: () => new TextDecoder("utf-8", {fatal: false}),
      DC: (b, o) => new DataView(b, o),
      DD: x0 => x0.state,
      DE: x0 => x0.debugShowSemanticsNodes,
      DF: (x0,x1) => { x0.method = x1 },
      DG: x0 => globalThis.parseFloat(x0),
      DH: x0 => x0.clientWidth,
      DI: x0 => x0.disconnect(),
      DJ: x0 => x0.head,
      DK: x0 => x0.body,
      DL: (x0,x1) => x0.key(x1),
      E: (exn) => {
        let stackString = exn.toString();
        let frames = stackString.split('\n');
        let drop = 4;
        if (frames[0].startsWith('Error')) {
            drop += 1;
        }
        return frames.slice(drop).join('\n');
      },
      EB: s => s.trimLeft(),
      EC: (b, o, l) => new DataView(b, o, l),
      ED: x0 => x0.hash,
      EE: (o, c) => o instanceof c,
      EF: (x0,x1) => { x0.noValidate = x1 },
      EG: (x0,x1) => x0.getComputedStyle(x1),
      EH: x0 => x0.innerWidth,
      EI: (x0,x1) => x0.start(x1),
      EJ: () => globalThis.document,
      EK: () => globalThis.document,
      EL: x0 => x0.length,
      F: () => new Error().stack,
      FB: (l, r) => l === r,
      FC: Function.prototype.call.bind(DataView.prototype.getUint8),
      FD: (x0,x1,x2) => x0.removeEventListener(x1,x2),
      FE: x0 => x0.vendor,
      FF: x0 => x0.isConnected,
      FG: x0 => x0.documentElement,
      FH: (x0,x1) => x0.removeChild(x1),
      FI: (x0,x1) => x0.stop(x1),
      FJ: x0 => x0.naturalHeight,
      FK: (x0,x1) => { x0.display = x1 },
      FL: (x0,x1,x2) => x0.setItem(x1,x2),
      G: s => JSON.stringify(s),
      GB: s => s.toUpperCase(),
      GC: Function.prototype.call.bind(DataView.prototype.setUint8),
      GD: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      GE: (x0,x1) => x0.createTextNode(x1),
      GF: x0 => x0.click(),
      GG: x0 => x0.computedStyleMap(),
      GH: x0 => x0.firstChild,
      GI: x0 => x0.createBufferSource(),
      GJ: x0 => x0.naturalWidth,
      GK: x0 => x0.style,
      GL: (x0,x1) => x0.querySelector(x1),
      H: Function.prototype.call.bind(Number.prototype.toString),
      HB: Object.is,
      HC: Function.prototype.call.bind(DataView.prototype.getFloat64),
      HD: x0 => x0.state,
      HE: (x0,x1) => { x0.nonce = x1 },
      HF: (x0,x1) => x0.getElementsByClassName(x1),
      HG: (x0,x1) => x0.get(x1),
      HH: x0 => x0.viewConstraints,
      HI: (x0,x1) => x0.connect(x1),
      HJ: (x0,x1) => { x0.pointerEvents = x1 },
      HK: (x0,x1) => { x0.download = x1 },
      HL: (x0,x1) => { x0.id = x1 },
      I: Function.prototype.call.bind(String.prototype.indexOf),
      IB: (x0,x1) => x0.test(x1),
      IC: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Float64Array) return 1;
        return 2;
      },
      ID: (x0,x1,x2) => x0.addEventListener(x1,x2),
      IE: x0 => x0.nonce,
      IF: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmF32ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      IG: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      IH: x0 => x0.hostElement,
      II: x0 => x0.destination,
      IJ: (x0,x1) => { x0.src = x1 },
      IK: (x0,x1) => { x0.href = x1 },
      IL: x0 => x0.extraAssets,
      J: (s, p, i) => s.lastIndexOf(p, i),
      JB: (a, i, v) => a[i] = v,
      JC: (t, s) => t.set(s),
      JD: (x0,x1) => x0.go(x1),
      JE: () => globalThis.window.flutterConfiguration,
      JF: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmF64ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      JG: x0 => x0.matches,
      JH: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      JI: (x0,x1) => { x0.loop = x1 },
      JJ: x0 => x0.src,
      JK: (x0,x1) => x0.createElement(x1),
      JL: x0 => x0.fontManifest,
      K: (exn) => {
        if (exn instanceof Error) {
          return exn.stack;
        } else {
          return null;
        }
      },
      KB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI8ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      KC: Function.prototype.call.bind(DataView.prototype.setFloat32),
      KD: (x0,x1) => x0.append(x1),
      KE: (x0,x1) => x0.attachShadow(x1),
      KF: (x0,x1) => x0.contains(x1),
      KG: (x0,x1) => x0.matchMedia(x1),
      KH: x0 => ({runApp: x0}),
      KI: (x0,x1) => { x0.buffer = x1 },
      KJ: x0 => x0.close(),
      KK: Function.prototype.call.bind(DataView.prototype.getBigUint64),
      KL: x0 => x0.assetManifest,
      L: o => o === undefined,
      LB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI16ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      LC: Function.prototype.call.bind(DataView.prototype.getFloat32),
      LD: (x0,x1) => { x0.textContent = x1 },
      LE: x0 => x0.preventDefault(),
      LF: (s) => +s,
      LG: x0 => x0.matches,
      LH: Function.prototype.call.bind(DataView.prototype.setBigInt64),
      LI: x0 => x0.currentTime,
      LJ: x0 => x0.height,
      LK: (x0,x1) => x0.getRandomValues(x1),
      LL: x0 => x0.buildConfig,
      M: o => String(o),
      MB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI32ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      MC: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Float32Array) return 1;
        return 2;
      },
      MD: (ms, c) =>
      setTimeout(() => dartInstance.exports.$invokeCallback(c),ms),
      ME: (x0,x1) => x0.contains(x1),
      MF: x0 => x0.target,
      MG: x0 => x0.timeStamp,
      MH: Function.prototype.call.bind(DataView.prototype.getBigInt64),
      MI: () => new AudioContext(),
      MJ: x0 => x0.width,
      MK: () => globalThis.crypto,
      ML: x0 => x0.length,
      N: (c) =>
      queueMicrotask(() => dartInstance.exports.$invokeCallback(c)),
      NB: Function.prototype.call.bind(String.prototype.toLowerCase),
      NC: Function.prototype.call.bind(DataView.prototype.getUint32),
      ND: x0 => x0.parentElement,
      NE: (x0,x1) => x0.focus(x1),
      NF: (x0,x1) => x0.dispatchEvent(x1),
      NG: (x0,x1) => x0.hasAttribute(x1),
      NH: (o, start, length) => new BigInt64Array(o.buffer, o.byteOffset + start, length),
      NI: x0 => x0.resume(),
      NJ: (x0,x1,x2,x3,x4,x5) => x0.createImageBitmap(x1,x2,x3,x4,x5),
      NK: l => new DataView(new ArrayBuffer(l)),
      NL: x0 => x0.getReader(),
      O: (x0,x1) => x0.didCreateEngineInitializer(x1),
      OB: (o, p, r) => o.replace(p, () => r),
      OC: Function.prototype.call.bind(DataView.prototype.setUint32),
      OD: (x0,x1) => x0.querySelectorAll(x1),
      OE: (x0,x1) => x0.closest(x1),
      OF: (x0,x1) => x0.createEvent(x1),
      OG: x0 => x0.type,
      OH: () => typeof dartUseDateNowForTicks !== "undefined",
      OI: (x0,x1) => x0.decodeAudioData(x1),
      OJ: (x0,x1) => x0.createImageBitmap(x1),
      OK: o => o.byteLength,
      OL: x0 => x0.value,
      P: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      PB: (o, p, r) => o.replaceAll(p, () => r),
      PC: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Uint32Array) return 1;
        return 2;
      },
      PD: x0 => x0.length,
      PE: (x0,x1) => x0.getAttribute(x1),
      PF: (x0,x1,x2,x3) => x0.initEvent(x1,x2,x3),
      PG: (x0,x1) => x0.getModifierState(x1),
      PH: () => Date.now(),
      PI: x0 => x0.state,
      PJ: x0 => new Blob(x0),
      PK: x0 => x0.start(),
      PL: x0 => x0.done,
      Q: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      QB: (x0,x1) => x0[x1],
      QC: Function.prototype.call.bind(DataView.prototype.getInt32),
      QD: (x0,x1) => x0.item(x1),
      QE: x0 => x0.activeElement,
      QF: x0 => x0.readText(),
      QG: x0 => x0.buttons,
      QH: () => 1000 * performance.now(),
      QI: (x0,x1,x2) => ({body: x0,tag: x1,icon: x2}),
      QJ: x0 => x0.close(),
      QK: () => globalThis.Notification.requestPermission(),
      QL: x0 => x0.read(),
      R: (x0,x1) => ({initializeEngine: x0,autoStart: x1}),
      RB: x0 => x0.index,
      RC: Function.prototype.call.bind(DataView.prototype.setInt32),
      RD: x0 => x0.userAgent,
      RE: (x0,x1) => x0.add(x1),
      RF: x0 => x0.clipboard,
      RG: x0 => x0.ctrlKey,
      RH: x0 => new Uint8Array(x0),
      RI: (x0,x1) => new Notification(x0,x1),
      RJ: x0 => x0.naturalHeight,
      RK: (x0,x1,x2) => x0.insertBefore(x1,x2),
      RL: x0 => x0.body,
      S: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      SB: x0 => x0.flags,
      SC: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Int32Array) return 1;
        return 2;
      },
      SD: x0 => x0.maxTouchPoints,
      SE: x0 => x0.classList,
      SF: (x0,x1) => x0.writeText(x1),
      SG: x0 => x0.getBoundingClientRect(),
      SH: (x0,x1,x2) => x0.slice(x1,x2),
      SI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      SJ: x0 => x0.naturalWidth,
      SK: x0 => x0.id,
      SL: (x0,x1) => new OffscreenCanvas(x0,x1),
      T: x0 => new Promise(x0),
      TB: s => s.trim(),
      TC: o => o instanceof Uint16Array,
      TD: x0 => x0.platform,
      TE: x0 => x0.data,
      TF: x0 => x0.unlock(),
      TG: x0 => x0.y,
      TH: (x0,x1) => x0.decode(x1),
      TI: (x0,x1,x2) => x0.showNotification(x1,x2),
      TJ: (x0,x1) => { x0.src = x1 },
      TK: x0 => x0.offsetHeight,
      TL: x0 => x0.assetBase,
      U: (x0,x1,x2) => x0.call(x1,x2),
      UB: (a, s) => a.join(s),
      UC: Function.prototype.call.bind(DataView.prototype.getUint16),
      UD: x0 => x0.navigator,
      UE: x0 => x0.scrollTop,
      UF: (x0,x1) => x0.lock(x1),
      UG: x0 => x0.x,
      UH: (x0,x1) => x0.adoptText(x1),
      UI: x0 => x0.ready,
      UJ: x0 => x0.displayHeight,
      UK: x0 => x0.offsetWidth,
      UL: x0 => x0.loader,
      V: (constructor, args) => {
        const factoryFunction = constructor.bind.apply(
            constructor, [null, ...args]);
        return new factoryFunction();
      },
      VB: x0 => x0.random(),
      VC: Function.prototype.call.bind(DataView.prototype.setUint16),
      VD: s => new Date(s * 1000).getTimezoneOffset() * 60,
      VE: (handle) => clearTimeout(handle),
      VF: x0 => x0.orientation,
      VG: x0 => x0.top,
      VH: x0 => x0.first(),
      VI: x0 => x0.serviceWorker,
      VJ: x0 => x0.displayWidth,
      VK: x0 => x0.stopPropagation(),
      VL: () => globalThis._flutter,
      W: x0 => new Array(x0),
      WB: () => globalThis.Math,
      WC: o => o instanceof Int16Array,
      WD: Date.now,
      WE: (x0,x1) => x0.removeAttribute(x1),
      WF: (x0,x1) => x0.querySelector(x1),
      WG: x0 => x0.left,
      WH: x0 => x0.next(),
      WI: x0 => x0.navigator,
      WJ: x0 => x0.duration,
      WK: x0 => x0.disabled,
      X: o => [o],
      XB: (x0,x1) => x0.error(x1),
      XC: Function.prototype.call.bind(DataView.prototype.getInt16),
      XD: (x0,x1,x2) => x0.setAttribute(x1,x2),
      XE: (x0,x1) => { x0.value = x1 },
      XF: (x0,x1) => { x0.content = x1 },
      XG: x0 => x0.offsetTop,
      XH: x0 => x0.current(),
      XI: () => globalThis.window,
      XJ: (x0,x1) => ({frameIndex: x0,completeFramesOnly: x1}),
      XK: (x0,x1) => { x0.min = x1 },
      Y: (o0, o1) => [o0, o1],
      YB: () => globalThis.console,
      YC: Function.prototype.call.bind(DataView.prototype.setInt16),
      YD: (x0,x1,x2,x3) => x0.setProperty(x1,x2,x3),
      YE: (x0,x1) => { x0.value = x1 },
      YF: x0 => x0.head,
      YG: x0 => x0.scrollLeft,
      YH: (x0,x1) => new Intl.v8BreakIterator(x0,x1),
      YI: (x0,x1) => { x0.onclick = x1 },
      YJ: (x0,x1) => x0.decode(x1),
      YK: (x0,x1) => { x0.max = x1 },
      Z: (o0, o1, o2) => [o0, o1, o2],
      ZB: s => s.trimRight(),
      ZC: o => o instanceof Uint8ClampedArray,
      ZD: x0 => x0.style,
      ZE: x0 => x0.value,
      ZF: (x0,x1) => { x0.name = x1 },
      ZG: x0 => x0.offsetLeft,
      ZH: x0 => x0.v8BreakIterator,
      ZI: x0 => x0.focus(),
      ZJ: x0 => x0.image,
      ZK: (x0,x1) => { x0.disabled = x1 },
      a: (o0, o1, o2, o3) => [o0, o1, o2, o3],
      aB: (x0,x1,x2,x3) => x0.pushState(x1,x2,x3),
      aC: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Uint8Array) return 1;
        return 2;
      },
      aD: (x0,x1) => x0.createElement(x1),
      aE: x0 => x0.selectionDirection,
      aF: (x0,x1) => { x0.title = x1 },
      aG: x0 => x0.offsetParent,
      aH: () => globalThis.Intl,
      aI: x0 => x0.close(),
      aJ: x0 => x0.close(),
      aK: (x0,x1) => { x0.scrollLeft = x1 },
      b: (x0,x1,x2) => { x0[x1] = x2 },
      bB: () => ({}),
      bC: Function.prototype.call.bind(DataView.prototype.setInt8),
      bD: x0 => x0.body,
      bE: x0 => x0.selectionStart,
      bF: () => globalThis.document,
      bG: x0 => x0.offsetY,
      bH: (x0,x1) => x0.segment(x1),
      bI: () => globalThis.Notification.permission,
      bJ: (x0,x1,x2,x3,x4) => ({type: x0,data: x1,premultiplyAlpha: x2,colorSpaceConversion: x3,preferAnimation: x4}),
      bK: (x0,x1) => { x0.spellcheck = x1 },
      c: o => o,
      cB: (o, p, v) => o[p] = v,
      cC: Function.prototype.call.bind(DataView.prototype.getInt8),
      cD: x0 => x0.remove(),
      cE: x0 => x0.selectionEnd,
      cF: (x0,x1) => x0.vibrate(x1),
      cG: x0 => x0.offsetX,
      cH: x0 => x0.index,
      cI: x0 => new WeakRef(x0),
      cJ: x0 => new window.ImageDecoder(x0),
      cK: (x0,x1) => { x0.disabled = x1 },
      d: (o, p) => o[p],
      dB: () => [],
      dC: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Int8Array) return 1;
        return 2;
      },
      dD: (x0,x1) => x0.getPropertyValue(x1),
      dE: x0 => x0.value,
      dF: (o, p) => p in o,
      dG: x0 => x0.deltaMode,
      dH: x0 => x0.next(),
      dI: x0 => x0.deref(),
      dJ: x0 => x0.name,
      dK: (x0,x1,x2,x3,x4,x5,x6,x7,x8,x9) => x0.drawImage(x1,x2,x3,x4,x5,x6,x7,x8,x9),
      e: () => globalThis,
      eB: (a, i) => a.push(i),
      eC: (o, start, length) => new Float64Array(o.buffer, o.byteOffset + start, length),
      eD: (x0,x1) => x0.warn(x1),
      eE: x0 => x0.selectionDirection,
      eF: x0 => x0.arrayBuffer(),
      eG: x0 => x0.deltaY,
      eH: x0 => x0.value,
      eI: () => globalThis.WeakRef,
      eJ: x0 => x0.repetitionCount,
      eK: (x0,x1) => x0.getContext(x1),
      f: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      fB: b => !!b,
      fC: (o, start, length) => new Float32Array(o.buffer, o.byteOffset + start, length),
      fD: x0 => x0.console,
      fE: x0 => x0.selectionStart,
      fF: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof ArrayBuffer) return 1;
        if (globalThis.SharedArrayBuffer !== undefined &&
            o instanceof SharedArrayBuffer) {
          return 2;
        }
        return 3;
      },
      fG: x0 => x0.deltaX,
      fH: x0 => x0.done,
      fI: (o, offsetInBytes, lengthInBytes) => {
        var dst = new ArrayBuffer(lengthInBytes);
        new Uint8Array(dst).set(new Uint8Array(o, offsetInBytes, lengthInBytes));
        return new DataView(dst);
      },
      fJ: x0 => x0.frameCount,
      fK: (x0,x1) => { x0.height = x1 },
      g: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      gB: x0 => new Int8Array(x0),
      gC: (o, start, length) => new Uint32Array(o.buffer, o.byteOffset + start, length),
      gD: (x0,x1) => { x0.id = x1 },
      gE: x0 => x0.selectionEnd,
      gF: x0 => x0.status,
      gG: x0 => x0.wheelDeltaY,
      gH: (o, m, a) => o[m].apply(o, a),
      gI: (a, s, e) => a.slice(s, e),
      gJ: x0 => x0.selectedTrack,
      gK: (x0,x1) => { x0.width = x1 },
      h: (x0,x1) => ({addView: x0,removeView: x1}),
      hB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI8ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      hC: (o, start, length) => new Int32Array(o.buffer, o.byteOffset + start, length),
      hD: (x0,x1) => x0.requestAnimationFrame(x1),
      hE: (x0,x1) => { x0.name = x1 },
      hF: (x0,x1) => x0.fetch(x1),
      hG: x0 => x0.wheelDeltaX,
      hH: x0 => x0.iterator,
      hI: (x0,x1) => x0.createElement(x1),
      hJ: x0 => x0.completed,
      hK: (x0,x1) => x0.transferFromImageBitmap(x1),
      i: (x0,x1) => x0.exec(x1),
      iB: x0 => new Uint8Array(x0),
      iC: (o, start, length) => new Uint16Array(o.buffer, o.byteOffset + start, length),
      iD: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      iE: (x0,x1) => { x0.placeholder = x1 },
      iF: x0 => x0.content,
      iG: x0 => x0.bottom,
      iH: () => globalThis.Symbol,
      iI: (x0,x1) => x0.append(x1),
      iJ: x0 => x0.ready,
      iK: x0 => x0.rasterEndMilliseconds,
      j: x0 => x0.length,
      jB: x0 => new Uint8ClampedArray(x0),
      jC: (o, start, length) => new Int16Array(o.buffer, o.byteOffset + start, length),
      jD: x0 => x0.now(),
      jE: (x0,x1) => { x0.autocomplete = x1 },
      jF: x0 => x0.document,
      jG: x0 => x0.right,
      jH: (x0,x1) => new Intl.Segmenter(x0,x1),
      jI: (x0,x1,x2) => x0.insertRule(x1,x2),
      jJ: x0 => x0.tracks,
      jK: x0 => x0.rasterStartMilliseconds,
      k: o => o,
      kB: x0 => new Int16Array(x0),
      kC: (o, start, length) => new Uint8ClampedArray(o.buffer, o.byteOffset + start, length),
      kD: x0 => x0.performance,
      kE: (x0,x1) => { x0.type = x1 },
      kF: x0 => x0.language,
      kG: x0 => x0.clientY,
      kH: x0 => x0.Segmenter,
      kI: (x0,x1) => x0.add(x1),
      kJ: () => globalThis.window.ImageDecoder,
      kK: x0 => x0.imageBitmaps,
      l: o => {
        if (o === undefined || o === null) return 0;
        if (typeof o === 'number') return 1;
        return 2;
      },
      lB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI16ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      lC: (o, start, length) => new Int8Array(o.buffer, o.byteOffset + start, length),
      lD: (x0,x1) => x0.unregister(x1),
      lE: (x0,x1) => { x0.name = x1 },
      lF: (x0,x1,x2,x3) => x0.register(x1,x2,x3),
      lG: x0 => x0.clientX,
      lH: x0 => x0.buffer,
      lI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      lJ: x0 => x0.decode(),
      lK: x0 => x0.canvasKitMaximumSurfaces,
      m: (x0,x1) => { x0.lastIndex = x1 },
      mB: x0 => new Uint16Array(x0),
      mC: x0 => x0.history,
      mD: () => globalThis.window.FinalizationRegistry,
      mE: (x0,x1) => { x0.placeholder = x1 },
      mF: (x0,x1,x2,x3) => x0.addEventListener(x1,x2,x3),
      mG: x0 => x0.changedTouches,
      mH: x0 => x0.wasmMemory,
      mI: (x0,x1,x2) => x0.addEventListener(x1,x2),
      mJ: (x0,x1,x2,x3) => x0.open(x1,x2,x3),
      mK: x0 => x0.nextSibling,
      n: (s, m) => {
        try {
          return new RegExp(s, m);
        } catch (e) {
          return String(e);
        }
      },
      nB: x0 => new Int32Array(x0),
      nC: () => globalThis.window,
      nD: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      nE: (x0,x1) => { x0.scrollTop = x1 },
      nF: (x0,x1) => x0.querySelector(x1),
      nG: x0 => x0.key,
      nH: () => globalThis.window._flutter_skwasmInstance,
      nI: x0 => x0.preventDefault(),
      nJ: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      nK: (x0,x1) => x0.debug(x1),
      o: o => o instanceof RegExp,
      oB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI32ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      oC: x0 => x0.search,
      oD: x0 => new window.FinalizationRegistry(x0),
      oE: x0 => x0.tagName,
      oF: (x0,x1) => x0.querySelectorAll(x1),
      oG: x0 => x0.identifier,
      oH: () => new TextDecoder(),
      oI: x0 => x0.createRange(),
      oJ: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      oK: x0 => x0.hostElement,
      p: o => o,
      pB: x0 => new Uint32Array(x0),
      pC: o => {
        if (o === null || o === undefined) return 0;
        if (typeof(o) === 'string') return 1;
        return 2;
      },
      pD: x0 => x0.scale,
      pE: (x0,x1,x2) => x0.setSelectionRange(x1,x2),
      pF: x0 => x0.tabIndex,
      pG: x0 => x0.touches,
      pH: (map, o, v) => map.set(o, v),
      pI: (x0,x1) => x0.selectNode(x1),
      pJ: x0 => x0.send(),
      pK: x0 => x0.location,
      q: o => {
        if (o === undefined || o === null) return 0;
        if (typeof o === 'boolean') return 1;
        return 2;
      },
      qB: x0 => new Float32Array(x0),
      qC: x0 => x0.location,
      qD: x0 => x0.visualViewport,
      qE: (x0,x1,x2) => x0.setSelectionRange(x1,x2),
      qF: x0 => x0.parentNode,
      qG: x0 => x0.pressure,
      qH: (map, o) => map.get(o),
      qI: x0 => x0.getSelection(),
      qJ: x0 => x0.status,
      qK: (x0,x1) => x0.getModifierState(x1),
      r: x0 => x0.dotAll,
      rB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmF32ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      rC: x0 => x0.pathname,
      rD: x0 => x0.devicePixelRatio,
      rE: x0 => x0.visibilityState,
      rF: x0 => x0.clientY,
      rG: x0 => x0.tiltY,
      rH: () => new WeakMap(),
      rI: x0 => x0.removeAllRanges(),
      rJ: x0 => x0.response,
      rK: x0 => x0.metaKey,
      s: x0 => x0.unicode,
      sB: x0 => new Float64Array(x0),
      sC: (x0,x1,x2,x3) => x0.replaceState(x1,x2,x3),
      sD: (d, digits) => d.toFixed(digits),
      sE: x0 => x0.hasFocus(),
      sF: x0 => x0.clientX,
      sG: x0 => x0.tiltX,
      sH: x0 => x0.debugSkipFontRetryDelay,
      sI: (x0,x1) => x0.addRange(x1),
      sJ: (x0,x1,x2) => x0.setRequestHeader(x1,x2),
      sK: x0 => x0.altKey,
      t: x0 => x0.ignoreCase,
      tB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmF64ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      tC: o => {
        const proto = Object.getPrototypeOf(o);
        return proto === Object.prototype || proto === null;
      },
      tD: x0 => x0.maxHeight,
      tE: x0 => x0.relatedTarget,
      tF: x0 => x0.shiftKey,
      tG: x0 => x0.pointerType,
      tH: (x0,x1,x2) => x0.set(x1,x2),
      tI: () => globalThis.window,
      tJ: (x0,x1) => { x0.responseType = x1 },
      tK: x0 => x0.ctrlKey,
      u: x0 => x0.multiline,
      uB: x0 => new ArrayBuffer(x0),
      uC: o => Object.keys(o),
      uD: x0 => x0.maxWidth,
      uE: s => {
        if (/[[\]{}()*+?.\\^$|]/.test(s)) {
            s = s.replace(/[[\]{}()*+?.\\^$|]/g, '\\$&');
        }
        return s;
      },
      uF: x0 => x0.disconnect(),
      uG: x0 => x0.pointerId,
      uH: x0 => x0.fontFallbackBaseUrl,
      uI: (x0,x1) => { x0.innerText = x1 },
      uJ: () => new XMLHttpRequest(),
      uK: x0 => x0.isComposing,
      v: (string, token) => string.split(token),
      vB: (x0,x1,x2) => new Uint8Array(x0,x1,x2),
      vC: o => typeof o === 'function' && o[jsWrappedDartFunctionSymbol] === true,
      vD: x0 => x0.minHeight,
      vE: x0 => x0.keyCode,
      vF: x0 => new Intl.Locale(x0),
      vG: x0 => x0.getCoalescedEvents(),
      vH: (handle) => clearInterval(handle),
      vI: x0 => x0.offsetY,
      vJ: () => {
        // On browsers return `globalThis.location.href`
        if (globalThis.location != null) {
          return globalThis.location.href;
        }
        return null;
      },
      vK: x0 => x0.code,
      w: o => o instanceof Array,
      wB: (x0,x1,x2) => new DataView(x0,x1,x2),
      wC: f => f.dartFunction,
      wD: x0 => x0.minWidth,
      wE: (x0,x1) => x0.scrollIntoView(x1),
      wF: x0 => x0.region,
      wG: x0 => x0.blur(),
      wH: (ms, c) =>
      setInterval(() => dartInstance.exports.$invokeCallback(c), ms),
      wI: x0 => x0.offsetX,
      wJ: x0 => ({type: x0}),
      wK: x0 => x0.repeat,
      x: (a, i) => a[i],
      xB: (o, p) => o[p],
      xC: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      xD: x0 => x0.height,
      xE: x0 => x0.multiViewEnabled,
      xF: x0 => x0.script,
      xG: x0 => x0.button,
      xH: () => Date.now(),
      xI: x0 => x0.button,
      xJ: (x0,x1) => new Blob(x0,x1),
      xK: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      y: a => a.length,
      yB: (o) => new DataView(o.buffer, o.byteOffset, o.byteLength),
      yC: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      yD: x0 => x0.width,
      yE: x0 => x0.parent,
      yF: x0 => x0.language,
      yG: (x0,x1) => x0.prepend(x1),
      yH: (a, i) => a.splice(i, 1),
      yI: x0 => x0.classList,
      yJ: x0 => globalThis.URL.createObjectURL(x0),
      yK: x0 => x0.userAgent,
      z: (string, times) => string.repeat(times),
      zB: Function.prototype.call.bind(Object.getOwnPropertyDescriptor(DataView.prototype, 'byteLength').get),
      zC: (p, s, f) => p.then(s, (e) => f(e, e === undefined)),
      zD: x0 => x0.screen,
      zE: (x0,x1) => x0.replaceWith(x1),
      zF: x0 => x0.languages,
      zG: x0 => x0.innerHeight,
      zH: a => a.pop(),
      zI: (x0,x1) => { x0.height = x1 },
      zJ: (x0,x1) => x0.appendChild(x1),
      zK: (x0,x1,x2,x3) => x0.open(x1,x2,x3),

    };

    const baseImports = {
      _: dart2wasm,
      Math: Math,
      Date: Date,
      Object: Object,
      Array: Array,
      Reflect: Reflect,
      WebAssembly: {
        JSTag: WebAssembly.JSTag,
      },
      "": new Proxy({}, { get(_, prop) { return prop; } }),

    };

    

    dartInstance = await WebAssembly.instantiate(this.module, {
      ...baseImports,
      ...additionalImports,
      
    });

    return new InstantiatedApp(this, dartInstance);
  }
}

class InstantiatedApp {
  constructor(compiledApp, instantiatedModule) {
    this.compiledApp = compiledApp;
    this.instantiatedModule = instantiatedModule;
  }

  // Call the main function with the given arguments.
  invokeMain(...args) {
    this.instantiatedModule.exports.$invokeMain(args);
  }
}
