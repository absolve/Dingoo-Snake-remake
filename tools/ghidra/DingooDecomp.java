// Ghidra 脚本：按 targets.txt 批量反编译（每行 "名字<TAB>0x地址"）
// 用法：analyzeHeadless ... -process code_80A00000.bin -noanalysis \
//       -scriptPath tools/ghidra -postScript DingooDecomp.java
import ghidra.app.script.GhidraScript;
import ghidra.app.decompiler.DecompInterface;
import ghidra.app.decompiler.DecompileResults;
import ghidra.program.model.address.Address;
import ghidra.program.model.listing.Function;
import java.io.BufferedReader;
import java.io.File;
import java.io.FileReader;
import java.io.PrintWriter;

public class DingooDecomp extends GhidraScript {

	private static final String DIR = "E:\\Dingoo-Snake-remake\\extracted\\code";

	@Override
	public void run() throws Exception {
		File tsv = new File(DIR + "\\targets.txt");
		if (!tsv.isFile()) {
			println("没有 targets.txt");
			return;
		}
		DecompInterface ifc = new DecompInterface();
		ifc.openProgram(currentProgram);
		try (BufferedReader r = new BufferedReader(new FileReader(tsv))) {
			String line;
			while ((line = r.readLine()) != null) {
				line = line.trim();
				if (line.isEmpty() || line.startsWith("#")) {
					continue;
				}
				String[] p = line.split("\t");
				if (p.length < 2) {
					continue;
				}
				Address addr = toAddr(p[1]);
				Function f = getFunctionAt(addr);
				if (f == null) {
					try {
						f = createFunction(addr, p[0]);
					}
					catch (Exception e) {
						println("无法建函数：" + p[0] + " " + p[1]);
						continue;
					}
					disassemble(addr);
				}
				DecompileResults res = ifc.decompileFunction(f, 200, monitor);
				if (!res.decompileCompleted()) {
					println("反编译失败：" + p[0] + " -> " + res.getErrorMessage());
					continue;
				}
				try (PrintWriter w = new PrintWriter(new File(DIR + "\\" + p[0] + ".c"))) {
					w.println("// " + p[0] + " @ " + p[1] + "  (" + f.getBody().getNumAddresses() + " bytes)");
					w.println(res.getDecompiledFunction().getC());
				}
				println("已导出 " + p[0] + ".c");
			}
		}
		ifc.dispose();
	}
}
