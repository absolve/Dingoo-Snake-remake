// Ghidra 脚本：打印 targets.txt 里每个函数调用了谁（用于顺着调用链往下挖）
// 用法：analyzeHeadless ... -process code_80A00000.bin -noanalysis \
//       -scriptPath tools/ghidra -postScript DingooCallGraph.java
import ghidra.app.script.GhidraScript;
import ghidra.program.model.address.Address;
import ghidra.program.model.listing.Function;
import ghidra.program.model.listing.Instruction;
import ghidra.program.model.listing.InstructionIterator;
import java.io.BufferedReader;
import java.io.File;
import java.io.FileReader;
import java.util.Map;
import java.util.TreeMap;

public class DingooCallGraph extends GhidraScript {

	private static final String DIR = "E:\\Dingoo-Snake-remake\\extracted\\code";

	@Override
	public void run() throws Exception {
		try (BufferedReader r = new BufferedReader(new FileReader(new File(DIR + "\\targets.txt")))) {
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
				Function f = getFunctionAt(toAddr(p[1]));
				if (f == null) {
					println("== " + p[0] + " 没有函数");
					continue;
				}
				Map<String, Integer> calls = new TreeMap<>();
				InstructionIterator it = currentProgram.getListing().getInstructions(f.getBody(), true);
				while (it.hasNext()) {
					Instruction ins = it.next();
					if (!ins.getFlowType().isCall()) {
						continue;
					}
					for (Address target : ins.getFlows()) {
						Function callee = getFunctionAt(target);
						String key = callee == null ? (target + " ?") : (callee.getEntryPoint() + " " + callee.getName());
						calls.merge(key, 1, Integer::sum);
					}
				}
				println("== " + p[0] + " (" + p[1] + ") 调用了 " + calls.size() + " 个函数");
				for (Map.Entry<String, Integer> e : calls.entrySet()) {
					println("   " + e.getKey() + "  x" + e.getValue());
				}
			}
		}
	}
}
