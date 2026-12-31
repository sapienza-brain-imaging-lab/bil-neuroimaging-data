function this = searchlight (this, func, arg)
	%SEARCHLIGHT      Apply a searchlight to a dataset
	%
	%  Y = searchlight(X, FUNC), where X is a dataset, moves a searchlight
	%  of a fixed size along each volume or surface structure in the dataset,
	%  i.e, defines a moving neighborhood centered in turn on each voxel or
	%  node in the structure, and applies the function FUNC to each of such
	%  neighborhoods, setting back the results of the function as the
	%  value of the center node in the output dataset Y.
	%
	%  X can be a dataset array: in this case the datasets must all have the
	%  same space. Use this option when you want to combine multiple
	%  datasets in the neighborhood computation. If you instead want to
	%  apply the same computation to multiple datasets independently, loop
	%  over them and call SEARCHLIGHT for each dataset in turn.
	%
	%  FUNC must be a handle to a function which accepts an m-by-n-by-p matrix
	%  as an argument, where m is the number of rows in datasets X, n is
	%  the number of voxels/nodes in the neighborhood, and and p is the
	%  number of analyzed datasets. FUNC must return a q-by-1 column
	%  vector, where q will determine the number of rows of the output
	%  dataset Y.
	%
	%  searchlight(X, FUNC, 'Property1', VAL1, 'Property2', VAL2, ...)
	%  allows to set up other options as follows:
	%
	%    'Structures'           limit the analysis to the specified
	%                           structures (for CIFTI datasets)
	%
	%    'Neighborhood'         width of the neighborhood: 1 (default)
	%                           means that only the immediate neighbours of
	%                           the center voxel/node are included; 2 includes
	%                           the neighbours of the neighbours, etc.
	%
	%
	%  Cache of intermediate computations
	%
	%  In some cases, the computation to be performed may consist of a
	%  first step which is computed at each single voxel, followed by a
	%  second step at the neighborhood level. In such cases, time can be
	%  saved by caching the results of the first step so that you don't
	%  need to recompute it when the same voxel is re-used in a different
	%  neighborhood. To implement caching, your function should accept two
	%  input arguments and return two output arguments:
	%    - the first input argument is the m-by-n-by-p data matrix as above
	%    - the first output argument is the q-by-1 matrix of neighborhood
	%      results as above
	%    - the second output argument will be an 1-by-n cell array of voxel
	%      intermediate results to be cached for future calls
	%    - the second input argument will be an 1-by-n cell array of cached
	%      intermediate results for the n voxels from previous calls,
	%      containing empty values for voxels which have no cached results
	%  So, your function should first check the second input argument and
	%  fill in empty columns by performing the first step on the
	%  corresponding voxels, using data from the corresponding columns of
	%  the first input argument. Then it should compute the neighborhood
	%  function and return its results as the first ouput argument, and the
	%  filled-in voxel cached results as the second output argument. The
	%  cache will be internally managed so that voxel data which have been
	%  fully used are discarded in order to save memory.

	arguments
		this(1,:)					ni.dataset.Dataset
		func(1,1)					function_handle
		arg.Structures(1,:)			{mustBeA(arg.Structures,["numeric","logical","char","string","cell","ni.types.BrainStructure"])} = []
		arg.Neighborhood(1,1)		double {mustBeInteger, mustBePositive} = 1
	end

	if isempty(this)
		return;
	end
	assert(hasBrainModel(this(1)), 'The SEARCHLIGHT function requires a dataset with a brain model.');
	assert(sameSpace(this), 'The SEARCHLIGHT function requires datasets to have the same space.');
	assert(size(unique(cat(1, this.dim), 'rows'),1) == 1, 'The SEARCHLIGHT functions requires datasets to have the same number of rows.');

	if isfield(arg, 'Structures')
		for i=1:length(this)
			this(i) = extract(this(i), 'Structures', arg.Structures);
		end
	end
	volume = this(1).space.volume;

	[structure, datasetIndex] = findStructure(this(1).space, []);
	for j=1:length(structure)
		if isVolume(structure(j))
			if isequal(structure(j).voxelList, 1:prod(volume.numVoxels))
				space = volume;
			else
				space = subvolume(volume, structure(j).voxelList);
			end
			y = NaN(this(1).dim(1), length(datasetIndex{j}));
			for i=1:length(this)
				y(:,:,i) = this(i).data(:, datasetIndex{j});
			end
		else
			space = findSurface(this(i).surfaceSet, 'numNodes', structure(j).numNodes, 'brainStructure', structure(j).brainStructure, 'scalar', true);
			y = NaN(this(i).dim(1), space.numNodes, length(this));
			for i=1:length(this)
				y(:, structure(j).nodeList, i) = this(i).data(:, datasetIndex{j});
			end
		end

		y = searchlight(space, y, func, arg.Neighborhood);
		if j == 1
			Y = zeros(size(y,1), this(1).dim(2), class(y));
		end
		Y(:, datasetIndex{j}) = y;
		clear y
	end

	this = ni.dataset.Dataset(ni.types.dimensions.Maps("Map" + (1:size(Y,1))), this(1).space, Y);
end
