// YouTube asks the browser which video formats it can play before choosing
// one. Answering no to VP8, VP9 and AV1 leaves H.264, the only one of them a
// Haswell-era Intel chip decodes in hardware. Runs in the page's own world,
// before YouTube's player script, so the player sees these answers.
(() => {
  const unwanted = /vp0?8|vp0?9|av01|webm/i
  const refuses = (type) => unwanted.test(String(type || ""))

  for (const source of [window.MediaSource, window.ManagedMediaSource]) {
    if (!source || typeof source.isTypeSupported !== "function") continue
    const supported = source.isTypeSupported.bind(source)
    source.isTypeSupported = (type) => !refuses(type) && supported(type)
  }

  const canPlay = HTMLMediaElement.prototype.canPlayType
  HTMLMediaElement.prototype.canPlayType = function (type) {
    return refuses(type) ? "" : canPlay.call(this, type)
  }

  const capabilities = navigator.mediaCapabilities
  if (capabilities && typeof capabilities.decodingInfo === "function") {
    const decodingInfo = capabilities.decodingInfo.bind(capabilities)
    capabilities.decodingInfo = (configuration) => {
      const type = configuration && configuration.video ? configuration.video.contentType : ""
      if (refuses(type)) return Promise.resolve({ supported: false, smooth: false, powerEfficient: false })
      return decodingInfo(configuration)
    }
  }
})()
