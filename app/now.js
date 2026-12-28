// 每半秒看一眼系统的「正在播放」，只有名单里的音乐软件在放才往外说；浏览器、视频这些一律不说
// 用法：osascript -l JavaScript now.js 编号1,编号2
ObjC.import('Foundation'); ObjC.import('unistd')
function run(a) {
  $.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/MediaRemote.framework/').load
  const ok = a[0].split(','), R = $.NSClassFromString('MRNowPlayingRequest'), out = $.NSFileHandle.fileHandleWithStandardOutput, dad = $.getppid(); let pic = ''
  const say = o => out.writeData($(JSON.stringify(o) + '\n').dataUsingEncoding(4)), none = x => { try { return !x || x.isNil() } catch (e) { return true } }
  while ($.getppid() == dad) {
    let o = {}
    try {
      const p = R.localNowPlayingPlayerPath, c = none(p) ? null : p.client, it = R.localNowPlayingItem
      let id = none(c) || none(c.bundleIdentifier) ? '' : ObjC.unwrap(c.bundleIdentifier); if (!ok.includes(id) && !none(c) && !none(c.parentApplicationBundleIdentifier)) id = ObjC.unwrap(c.parentApplicationBundleIdentifier)
      if (ok.includes(id) && !none(it)) {
        const i = it.nowPlayingInfo, g = k => { const v = i.valueForKey('kMRMediaRemoteNowPlayingInfo' + k); return none(v) ? null : v }, u = k => { const v = g(k); return v ? ObjC.unwrap(v) : null }, s = g('Timestamp')
        o = { app: id, on: !!R.localIsPlaying, name: u('Title') || '', artist: u('Artist') || '', album: u('Album') || '', length: u('Duration') || 0, at: u('ElapsedTime'), stamp: s ? s.timeIntervalSince1970 : null }
        const d = g('ArtworkData'), key = o.name + '|' + o.artist + '|' + (d ? d.length : 0)
        if (d && key != pic && d.length < 6e6) { pic = key; o.pic = ObjC.unwrap(d.base64EncodedStringWithOptions(0)) }
      }
    } catch (e) { o = { bad: String(e).slice(0, 120) } }
    o.t = $.NSDate.date.timeIntervalSince1970; say(o); delay(.5)
  }
}
