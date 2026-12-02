// Ghidra 脚本：用 GCC Itanium RTTI 名字反查 type_info → vtable，把虚函数槽建成函数，
// 并导出 vtable 表 + 反编译 Snake::GameEngine 的全部槽。
// 用法（无头）：
//   analyzeHeadless <工程目录> dingoo_snake -process code_80A00000.bin -noanalysis \
//       -scriptPath tools/ghidra -postScript DingooVtableScript.java
import ghidra.app.script.GhidraScript;
import ghidra.app.decompiler.DecompInterface;
import ghidra.app.decompiler.DecompileResults;
import ghidra.program.model.address.Address;
import ghidra.program.model.listing.Function;
import ghidra.program.model.mem.MemoryBlock;
import java.io.File;
import java.io.PrintWriter;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

public class DingooVtableScript extends GhidraScript {

	private static final String OUT_DIR = "E:\\Dingoo-Snake-remake\\extracted\\code";

	/** RTTI 里能直接看到的 15 个类，地址取自 strings.tsv */
	private static final String[][] CLASSES = {
		{"Snake::Item", "0x80A3ECDC"},
		{"Snake::GameEngine", "0x80A3ED44"},
		{"Snake::Food", "0x80A3FAA4"},
		{"Snake::BonusFood", "0x80A3F72C"},
		{"Snake::GoldenStar", "0x80A3FB28"},
		{"Snake::SilverStar", "0x80A3F460"},
		{"Snake::ColorEgg", "0x80A3F7B0"},
		{"Snake::MagicComp", "0x80A3F2A8"},
		{"Snake::SuperComp", "0x80A3F570"},
		{"Snake::Reviver", "0x80A3F3DC"},
		{"Snake::Activator", "0x80A3F5F8"},
		{"Snake::StomachPill", "0x80A3F4E8"},
		{"Snake::DigestPill", "0x80A3F8E4"},
		{"Snake::DreamPassage", "0x80A3F970"},
		{"s2d::VID_impl", "0x80A3ED78"},
		{"s2d::Engine", "0x80A3F0A8"},
		{"s2d::FadeShader", "0x80A3F0DC"},
		{"s2d::BasicShader", "0x80A3F14C"},
	};

	private Map<Integer, List<Long>> pointers;
	private long codeStart = 0x80A00000L;
	private long codeEnd = 0x80A48DC0L;

	@Override
	public void run() throws Exception {
		buildPointerIndex();
		println("pointer index: " + pointers.size() + " distinct values");

		File out = new File(OUT_DIR + "\\vtables.tsv");
		try (PrintWriter w = new PrintWriter(out)) {
			w.println("class\tvtable\taddress_point\tslot\ttarget\tsize\tcalls");
			for (String[] c : CLASSES) {
				int nameAddr = (int) Long.parseLong(c[1].substring(2), 16);
				List<Long> holders = pointers.get(nameAddr);
				if (holders == null) {
					println("找不到 " + c[0] + " 的名字引用");
					continue;
				}
				for (long h : holders) {
					long typeInfo = h - 4;              // type_info: [0]自身vtable [1]name
					List<Long> vt = pointers.get((int) typeInfo);
					if (vt == null) {
						continue;
					}
					for (long slotPtrHolder : vt) {
						long vs = slotPtrHolder - 4;     // vtable: [0]offset [1]typeinfo [2-]func
						dumpVtable(w, c[0], vs);
					}
				}
			}
		}
		println("已导出 vtables.tsv");
	}

	/** 把镜像里所有已初始化字节按 4 字节读一遍，建「值 → 存放地址」索引 */
	private void buildPointerIndex() throws Exception {
		pointers = new HashMap<>(1 << 17);
		for (MemoryBlock b : currentProgram.getMemory().getBlocks()) {
			if (!b.isInitialized() || b.getSize() > 8L * 1024 * 1024) {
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

	private void dumpVtable(PrintWriter w, String cls, long vs) throws Exception {
		long ap = vs + 8;                            // address point = 第一个虚函数槽
		List<Long> slots = new ArrayList<>();
		for (int i = 0; i < 60; i++) {
			int v = intAt(ap + i * 4L);
			long val = ((long) v) & 0xffffffffL;   // getInt 是带符号的，地址会变负数
			if (val < codeStart || val >= codeEnd) {
				break;
			}
			if (getInstructionAt(toAddr(val)) == null) {
				break;                               // 槽里的不是指令 → vtable 结束
			}
			slots.add(val);
		}
		if (slots.isEmpty()) {
			return;
		}
		String tag = cls.replace("::", "_");
		println(cls + " vtable @ 0x" + Long.toHexString(vs) + "  slots=" + slots.size());

		for (int i = 0; i < slots.size(); i++) {
			long target = slots.get(i);
			Address addr = toAddr(target);
			Function f = getFunctionAt(addr);
			if (f == null) {
				try {
					f = createFunction(addr, tag + "_vf" + (i < 10 ? "0" : "") + i);
				}
				catch (Exception e) {
					println("建函数失败 " + Long.toHexString(target) + ": " + e.getMessage());
					continue;
				}
			}
			else if (f.getName().startsWith("FUN_")) {
				try {
					f.setName(tag + "_vf" + (i < 10 ? "0" : "") + i, ghidra.program.model.symbol.SourceType.USER_DEFINED);
				}
				catch (Exception e) {
					// 名字冲突就算了
				}
			}
			if (f == null) {
				continue;
			}
			// 记录调用次数
			int calls = 0;
			ghidra.program.model.symbol.ReferenceIterator refs =
				currentProgram.getReferenceManager().getReferencesTo(addr);
			while (refs.hasNext()) {
				refs.next();
				calls++;
			}
			w.println(cls + "\t0x" + Long.toHexString(vs) + "\t0x" + Long.toHexString(ap)
				+ "\t" + i + "\t0x" + Long.toHexString(target)
				+ "\t" + f.getBody().getNumAddresses() + "\t" + calls);
		}

		if ("Snake::GameEngine".equals(cls)) {
			decompileSlots(slots, tag);
		}
	}

	private void decompileSlots(List<Long> slots, String tag) throws Exception {
		DecompInterface ifc = new DecompInterface();
		ifc.openProgram(currentProgram);
		for (int i = 0; i < slots.size(); i++) {
			Function f = getFunctionAt(toAddr(slots.get(i)));
			if (f == null) {
				continue;
			}
			DecompileResults res = ifc.decompileFunction(f, 180, monitor);
			if (!res.decompileCompleted()) {
				continue;
			}
			try (PrintWriter w = new PrintWriter(new File(OUT_DIR + "\\" + tag + "_vf"
				+ (i < 10 ? "0" : "") + i + ".c"))) {
				w.println("// " + f.getName() + " @ " + f.getEntryPoint());
				w.println(res.getDecompiledFunction().getC());
			}
		}
		ifc.dispose();
		println("已导出 " + tag + " 的槽反编译结果");
	}

	private int intAt(long addr) throws Exception {
		return currentProgram.getMemory().getInt(toAddr(addr));
	}
}
