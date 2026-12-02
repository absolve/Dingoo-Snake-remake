// Ghidra 脚本：诊断 RTTI 结构 —— 打印 mangled 名字的引用位置及其周边 dword
// 用法：analyzeHeadless ... -noanalysis -scriptPath tools/ghidra -postScript DingooRttiProbe.java
import ghidra.app.script.GhidraScript;
import ghidra.program.model.mem.MemoryBlock;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

public class DingooRttiProbe extends GhidraScript {

	private static final String[] NAMES = {
		"0x80A3ECDC", "0x80A3ED44", "0x80A3ED78", "0x80A3F0A8", "0x80A3F0DC",
		"0x80A3F14C", "0x80A3F2A8", "0x80A3F3DC", "0x80A3F460", "0x80A3F4E8",
		"0x80A3F570", "0x80A3F5F8", "0x80A3F72C", "0x80A3F7B0", "0x80A3F8E4",
		"0x80A3F970", "0x80A3FAA4", "0x80A3FB28"
	};

	private Map<Integer, List<Long>> pointers;

	@Override
	public void run() throws Exception {
		buildIndex();
		for (String ns : NAMES) {
			long nameAddr = Long.parseLong(ns.substring(2), 16);
			List<Long> holders = pointers.get((int) nameAddr);
			println("== " + ns + " 引用数=" + (holders == null ? 0 : holders.size()));
			if (holders == null) {
				continue;
			}
			for (long h : holders) {
				StringBuilder sb = new StringBuilder("  holder=0x" + Long.toHexString(h) + "  ctx:");
				for (long d = -12; d <= 16; d += 4) {
					int v = intAt(h + d);
					sb.append(" [").append(d >= 0 ? "+" : "").append(d).append("]=0x")
						.append(Integer.toHexString(v));
				}
				println(sb.toString());
				long ti = h - 4;
				List<Long> refs = pointers.get((int) ti);
				println("    type_info 假设=0x" + Long.toHexString(ti) + " 被引用=" + (refs == null ? 0 : refs.size())
					+ (refs == null ? "" : (" 首个=0x" + Long.toHexString(refs.get(0)))));
			}
		}
	}

	private void buildIndex() throws Exception {
		pointers = new HashMap<>(1 << 17);
		for (MemoryBlock b : currentProgram.getMemory().getBlocks()) {
			if (!b.isInitialized()) {
				continue;
			}
			long start = b.getStart().getOffset();
			long size = b.getSize();
			byte[] buf = new byte[(int) size];
			b.getBytes(b.getStart(), buf);
			for (long i = 0; i + 4 <= size; i += 4) {
				int v = (buf[(int) i] & 0xff) | ((buf[(int) i + 1] & 0xff) << 8)
					| ((buf[(int) i + 2] & 0xff) << 16) | ((buf[(int) i + 3] & 0xff) << 24);
				List<Long> lst = pointers.get(v);
				if (lst == null) {
					lst = new ArrayList<>(2);
					pointers.put(v, lst);
				}
				lst.add(start + i);
			}
		}
	}

	private int intAt(long addr) throws Exception {
		return currentProgram.getMemory().getInt(toAddr(addr));
	}
}
