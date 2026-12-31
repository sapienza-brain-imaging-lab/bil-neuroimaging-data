classdef NodeSet < ni.types.structures.BrainModel & ni.types.structures.NodeList
	methods (Access = public)
		function this = NodeSet (numNodes, arg)
			arguments
				numNodes(1,1)	double {mustBeInteger, mustBePositive}
			end

			arguments (Repeating)
				arg
			end

			this = this@ni.types.structures.NodeList(numNodes);
			this = this@ni.types.structures.BrainModel(arg{:});
			this.type = ni.types.structures.StructureType.NodeSet;
		end
	end
	
	methods (Access = protected)
		function dim = computeDim (this)
			dim = length(this.nodeList);
		end
		
		function xyz = onGetLocation (this, ~)
			xyz = onGetLocation@ni.types.structures.NodeList(this);
		end
		
		function space = onGetGeometry (this, ~)
			mesh = findSurface(this.surfaceSet, 'numNodes', this.numNodes, 'brainStructure', this.brainStructure, 'fiducial', true, 'scalar', true, 'mesh', true);
			if isempty(mesh)
				topo = standardTopology(this.density, this.brainStructure);
				if isempty(topo)
					space = ni.types.Surface(length(this.nodeList));
					space.brainStructure = this.brainStructure;
				else
					space = extract(topo, this.nodeList);
				end
			else
				space = extract(mesh, this.nodeList);
			end
		end
	end
end