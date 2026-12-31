function D = dataset (fname, varargin)
	if isa(fname, 'ni.dataset.Dataset')
		D = fname;
	elseif isa(fname, 'ni.dataset.Map')
		D = fname;
	elseif isa(fname, 'ni.image.ImageFile')
		D = fname.dataset(varargin{:});
	else
		D = ni.load.image(fname);
		if isempty(D)
			D = ni.dataset.Dataset.empty;
		else
			D = D.dataset(varargin{:});
		end
	end
end
