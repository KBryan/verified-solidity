REACH = ../../reach

.PHONY: run
run:
	REACH_DOCKER=0 $(REACH) sol verifier.rsh
	REACH_DOCKER=0 $(REACH) sol index.rsh
	./foundry-test/run.sh
