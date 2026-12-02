// Ghidra 脚本：按 vtables.tsv 把每个类的所有槽反编译，输出 item_<类名>.c（一个类一个文件）
// 用法：analyzeHeadless ... -process code_80A00000.bin -noanalysis \
//       -scriptPath tools/ghidra -postScript DingooVtableDecomp.java
import ghidra.app.script.GhidraScript;
import ghidra.app.decompiler.DecompInterface;
import ghidra.app.decompiler.DecompileResults;
import ghidra.program.model.address.Address;
import ghidra.program.model.listing.Function;
import java.io.BufferedReader;
import java.io.File;
import java.io.FileReader;
import java.io.PrintWriter;
import java.util.LinkedHashMap;
import java.util.Map;

public class DingooVtableDecomp extends GhidraScript {

	private static final String DIR = "E:\\Dingoo-Snake-remake\\extracted\\code";

	@Override
	public void run() throws Exception {
		Map<String, StringBuilder> classes = new LinkedHashMap<>();
		DecompInterface ifc = new DecompInterface();
		ifc.openProgram(currentProgram);
		try (BufferedReader r = new BufferedReader(new FileReader(new File(DIR + "\\vtables.tsv")))) {
			String line = r.readLine();                 // 跳过表头
			while ((line = r.readLine()) != null) {
				String[] p = line.split("\t");
				if (p.length < 6 || !p[0].startsWith("Snake::")) {
					continue;
				}
				StringBuilder sb = classes.get(p[0]);
				if (sb == null) {
					sb = new StringBuilder();
					classes.put(p[0], sb);
				}
				sb.append("// ---- slot ").append(p[3]).append(" @ ").append(p[4])
					.append(" (").append(p[5]).append(" bytes) ----\n");
				Address addr = toAddr(p[4]);
				Function f = getFunctionAt(addr);
				if (f == null) {
					sb.append("// 无函数\n\n");
					continue;
				}
				DecompileResults res = ifc.decompileFunction(f, 150, monitor);
				if (res.decompileCompleted()) {
					sb.append(res.getDecompiledFunction().getC()).append("\n\n");
				}
				else {
					sb.append("// 反编译失败: ").append(res.getErrorMessage()).append("\n\n");
				}
			}
		}
		ifc.dispose();
		for (Map.Entry<String, StringBuilder> e : classes.entrySet()) {
			try (PrintWriter w = new PrintWriter(new File(DIR + "\\item_"
				+ e.getKey().replace("::", "_") + ".c"))) {
				w.println("// " + e.getKey() + " 全部虚函数槽");
				w.print(e.getValue());
			}
		}
		println("已导出 " + classes.size() + " 个类的槽反编译");
	}
}
