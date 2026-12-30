REACH = ../../reach

.PHONY: run
run: compile
	./algod-test/run.py

.PHONY: compile
compile:
	REACH_DOCKER=0 $(REACH) compile index.verum
