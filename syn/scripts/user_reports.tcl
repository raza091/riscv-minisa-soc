set GROUP {reg2reg in2reg reg2out in2out mem2reg reg2mem in2mem mem2out}
foreach g $GROUP {
    # try each group; groups that don't exist (e.g. mem* when USE_SRAM=0) are skipped
    catch { report_timing -group $g -max_paths 10 > ${REPORTS_DIR}/${DESIGN}_timing.$g.rpt }
}
