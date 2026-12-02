// Ghidra 脚本：给 Dingoo Snake 代码段打导入标签，并导出函数清单与入口反编译结果
// 用法（无头）：
//   analyzeHeadless <工程目录> dingoo_snake -process code_80A00000.bin -noanalysis \
//       -scriptPath tools/ghidra -postScript DingooDumpScript.java
import ghidra.app.script.GhidraScript;
import ghidra.app.decompiler.DecompInterface;
import ghidra.app.decompiler.DecompileResults;
import ghidra.program.model.address.Address;
import ghidra.program.model.listing.Function;
import ghidra.program.model.listing.FunctionIterator;
import ghidra.program.model.symbol.SourceType;
import java.io.BufferedReader;
import java.io.File;
import java.io.FileReader;
import java.io.PrintWriter;

public class DingooDumpScript extends GhidraScript {

	private static final String OUT_DIR = "E:\\Dingoo-Snake-remake\\extracted\\code";

	@Override
	public void run() throws Exception {
		int labeled = labelImports();
		int functions = dumpFunctions();
		decompileEntry();

		File report = new File(OUT_DIR + "\\ghidra_report.txt");
		try (PrintWriter w = new PrintWriter(report)) {
			w.println("program: " + currentProgram.getName());
			w.println("image base: " + currentProgram.getImageBase());
			w.println("imports labeled: " + labeled);
			w.println("functions: " + functions);
		}
		println("DingooDumpScript done: imports=" + labeled + " functions=" + functions);
	}

	/** 把 imports.tsv 里的 77 个导入桩打成标签 */
	private int labelImports() throws Exception {
		File tsv = new File(OUT_DIR + "\\imports.tsv");
		if (!tsv.isFile()) {
			println("找不到 imports.tsv，跳过标签");
			return 0;
		}
		int count = 0;
		try (BufferedReader r = new BufferedReader(new FileReader(tsv))) {
			String line;
			while ((line = r.readLine()) != null) {
				line = line.trim();
				if (line.isEmpty()) {
					continue;
				}
				String[] parts = line.split("\t");
				if (parts.length < 2) {
					continue;
				}
				Address addr = toAddr(parts[0]);
				try {
					createLabel(addr, parts[1], true, SourceType.IMPORTED);
					count++;
				}
				catch (Exception e) {
					println("标签失败 " + parts[1] + ": " + e.getMessage());
				}
			}
		}
		return count;
	}

	private int dumpFunctions() throws Exception {
		File out = new File(OUT_DIR + "\\ghidra_functions.tsv");
		int count = 0;
		try (PrintWriter w = new PrintWriter(out)) {
			w.println("address\tsize\tname");
			FunctionIterator it = currentProgram.getFunctionManager().getFunctions(true);
			while (it.hasNext()) {
				Function f = it.next();
				w.println(f.getEntryPoint() + "\t" + f.getBody().getNumAddresses() + "\t" + f.getName());
				count++;
			}
		}
		return count;
	}

	private void decompileEntry() throws Exception {
		DecompInterface ifc = new DecompInterface();
		ifc.openProgram(currentProgram);
		String[] targets = {"0x80A0040C", "0x80A003F4", "0x80A0227C", "0x80A007EC"};
		String[] names = {"AppMain", "getext", "main_init_80a0227c", "init_check_80a007ec"};
		for (int i = 0; i < targets.length; i++) {
			Address addr = toAddr(targets[i]);
			Function f = getFunctionAt(addr);
			if (f == null) {
				println("没有函数：" + targets[i]);
				continue;
			}
			DecompileResults res = ifc.decompileFunction(f, 120, monitor);
			if (!res.decompileCompleted()) {
				println("反编译失败：" + names[i] + " -> " + res.getErrorMessage());
				continue;
			}
			try (PrintWriter w = new PrintWriter(new File(OUT_DIR + "\\" + names[i] + ".c"))) {
				w.println("// " + names[i] + " @ " + targets[i]);
				w.println(res.getDecompiledFunction().getC());
			}
			println("已导出 " + names[i] + ".c");
		}
		ifc.dispose();
	}
}
