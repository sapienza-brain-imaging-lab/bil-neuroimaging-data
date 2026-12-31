function [that, dof] = svd (this, params)
	%SVD    Single value decomposition
	%
	%  C = SVD(X) performs a singular value decomposition with dimensionality
	%  reduction over the time-series dataset X with N rows, and returns a
	%  map dataset C with M rows, where M <= N. Each row in C is a
	%  component, so that C.data' * C.data gives the voxel-to-voxel
	%  correlation matrix.
	%
	%  [Y, DOF] = SVD(...) also returns the degrees of freedom for further
	%  correlation analyses. The degrees of freedom are also saved as 'dof'
	%  metadata to the CIFTI header in Y, if it has one.
	%
	%  SVD(X, 'lpf', LPF, 'hpf', HPF) specifies that the dataset has been
	%  band-pass filtered: this information is taken into consideration in
	%  the degrees-of-freedom computation.
	%
	%  SVD(X, 'weight', W) allows to specify a weight for each time point,
	%  with W being a column vector of weights with N rows.

	%  Y   = Q1*sqrtm(D)*R1';          (SVD decomposition)
	%  Q2  = Q1'*Y = sqrtm(D)*R1'      (components)
	%  Cxx = Y'*Y = R1*D*R1' = Q2'*Q2  (voxel-to-voxel correlation matrix)
	%  Ctt = Y*Y' = Q1*D*Q1            (time-by-time correlation matrix)
	%  Y   = Q1*Q2                     (time-by-voxel timeseries; unit norm)
	%  D   = diag(Q2*Q2')              (norms)

	arguments
		this(1,:)			ni.dataset.Dataset
		params.lpf(1,1)		double {mustBeReal, mustBePositive} = Inf
		params.hpf(1,1)		double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
		params.weight(:,1)	double {mustBeReal, mustBeFinite}
	end

	% Load datasets, check if time series
	if ~all(isTimeSeries(this))
		error('These datasets do not contain a time series.');
	end

	if isfield(params, 'weight')
		n = cat(1, this.dim);
		n = [0; cumsum(n(:,1))];
		assert(length(params.weight) == n(end), 'Invalid number of items in the weight vector.');
	end

	that = ni.dataset.Dataset.empty;
	dof = zeros(size(this));

	for i=1:length(this)

		% Read data and demean (eventually apply weight to time points)
		y = this(i).data(:,this(i).mask);
		if isfield(params, 'weight')
			w = params.weight((n(i)+1):n(i+1));
			y = y - sum(y .* w, 1) ./ max(eps, sum(w));
			y = y .* w;
		else
			y = y - mean(y, 1);
		end

		% Unit norm
		y = y ./ sqrt(max(eps, sum(y.^2, 1)));

		% SVD decomposition
		Cy = y * y';
		[Q1, D] = svd(Cy);
		D = diag(D);

		% Degrees of freedom
		freq = 1 / (2*this(i).rows.step);
		dof(i) = max(0, 1 + this(i).dim(1) * ...
			(min(freq, params.lpf) - params.hpf) / freq);

		% Dimensionality reduction
		dims = min([ceil(dof(i)), sum(D > 1e-8)]);
		Q2 = Q1(:,1:dims)' * y;

		% Save to dataset
		that(i) = ni.dataset.Dataset(ni.types.dimensions.Maps("Component " + (1:size(Q2,1))), this(i).space, Q2);
		that(i).mask = this(i).mask;
		createFile(that(i));
		if isCifti(that(i).source)
			that(i).source.header.extension.metadata.dof = dof(i);
		end
	end
end
